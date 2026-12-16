"""Portable checks for score grid, standard MIDI, mix and delivered MP4."""
import io
import json
import math
import shutil
import struct
import subprocess
import sys
import unittest
import wave
from array import array
from copy import deepcopy

from studio import ROOT, RATE, ScoreError, default_score, midi, validate, wav, seconds, inspect_ffmpeg


def read_vlq(data, endpoint):
    value = 0
    for _ in range(4):
        item = data[endpoint]
        endpoint += 1
        value = value * 128 + (item & 127)
        if item < 128:
            return value, endpoint
    raise AssertionError("invalid VLQ")


def parse_midi(data):
    assert data[:4] == b"MThd"
    length, format_, count, division = struct.unpack(">IHHH", data[4:14])
    assert length == 6 and format_ == 1
    out, pos = [], 14
    for _ in range(count):
        assert data[pos:pos+4] == b"MTrk"
        body_size = int.from_bytes(data[pos+4:pos+8], "big")
        body = data[pos+8:pos+8+body_size]
        track, tick, j = [], 0, 0
        while j < len(body):
            delta, j = read_vlq(body, j)
            tick += delta
            status = body[j]
            j += 1
            if status == 255:
                kind = body[j]
                length, j = read_vlq(body, j + 1)
                track.append((tick,status,kind,body[j:j+length]))
                j += length
            else:
                length = 1 if status & 240 in (0xc0, 0xd0) else 2
                assert status >= 128
                track.append((tick,status,None,body[j:j+length]))
                j += length
        assert j == len(body)
        assert track[-1][1:3] == (255,47)
        out.append(track)
        pos += 8 + body_size
    assert pos == len(data)
    return division, out


def pcm_array(data):
    result = array("h")
    result.frombytes(data)
    if sys.byteorder != "little":
        result.byteswap()
    return result


class ToolTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.score = default_score()
        with wave.open(io.BytesIO(wav(cls.score))) as stream:
            cls.wave_info = stream.getparams()
            cls.raw = pcm_array(stream.readframes(stream.getnframes()))

    def test_score_and_validation(self):
        self.assertEqual(self.score["totalUnits"],90)
        self.assertEqual(seconds(self.score),36.6)
        self.assertEqual(len(self.score["voices"]),5)
        self.assertEqual(sum(len(v["notes"]) for v in self.score["voices"]),109)
        self.assertEqual([s["start"] for s in self.score["sections"]],[0,24,54])
        broken = deepcopy(self.score)
        broken["voices"][0]["notes"][0][2] = 255
        with self.assertRaises(ScoreError):
            validate(broken)
        broken = deepcopy(self.score)
        broken["voices"][0]["notes"].append(broken["voices"][0]["notes"][0][:])
        with self.assertRaisesRegex(ScoreError,"重叠"):
            validate(broken)
        self.assertFalse(inspect_ffmpeg(None)[0])
        self.assertIn("FFmpeg",inspect_ffmpeg(None)[1])

    def test_wav(self):
        info = self.wave_info
        self.assertEqual((info.nchannels, info.sampwidth, info.framerate), (2,2,RATE))
        self.assertEqual(info.nframes, round(seconds(self.score)*RATE))
        peak = max(map(abs,self.raw))/32768
        rms = math.sqrt(sum((x / 32768)**2 for x in self.raw[::19])/len(self.raw[::19]))
        self.assertGreater(peak,.12)
        self.assertLess(peak,.85)
        self.assertGreater(rms,.02)
        self.assertNotEqual(self.raw[::2],self.raw[1::2])
        print(f"\nWAV {info.nframes / RATE:.3f}s; peak {20 * math.log10(peak):.2f} dBFS; RMS {20 * math.log10(rms):.2f} dBFS.")

    def test_midi_sample_and_tracks(self):
        data = midi(self.score)
        self.assertEqual(data,(ROOT/"examples"/"RedHood-preview.mid").read_bytes())
        division, tracks = parse_midi(data)
        self.assertEqual(division,480)
        self.assertEqual(len(tracks),6)
        tempo = [e for e in tracks[0] if e[2] == 0x51]
        self.assertEqual(int.from_bytes(tempo[0][3],"big"),800000)
        self.assertIn((0,255,0x58,b"\x06\x03\x24\x08"),tracks[0])
        self.assertEqual([e[0] for e in tracks[0] if e[2] == 6],[0,5760,12960])
        end_tick = 21600
        self.assertTrue(all(tr[-1][0]==end_tick for tr in tracks))
        self.assertAlmostEqual(end_tick / division * .8,36)
        for ch,(v, tr) in enumerate(zip(self.score["voices"],tracks[1:])):
            attacks=[e for e in tr if e[1] == 0x90 + ch]
            releases=[e for e in tr if e[1] == 0x80 + ch]
            self.assertEqual(len(attacks),len(v["notes"]))
            self.assertEqual(len(releases),len(attacks))
            self.assertTrue(any(e[1] == 0xc0+ch and e[3]==bytes([v["program"]]) for e in tr))
            self.assertEqual(sorted((e[0],*e[3]) for e in attacks),
                             sorted((round(a*240),pitch,vel) for a,_,pitch,vel,_ in v["notes"]))
        print("MIDI Format 1 / 480 PPQ / 36.0s / 1 conductor track + 5 instruments / 109 note events.")

    def test_mp4_streams_and_actual_mix(self):
        probe, encoder = shutil.which("ffprobe"), shutil.which("ffmpeg")
        if not probe or not encoder:
            self.skipTest("ffprobe/ffmpeg not on PATH")
        path = str(ROOT/"examples"/"RedHood-preview.mp4")
        desc = json.loads(subprocess.check_output([probe,"-v","error","-show_streams","-show_format","-of","json",path]))
        vid = next(s for s in desc["streams"] if s["codec_type"] == "video")
        aud = next(s for s in desc["streams"] if s["codec_type"] == "audio")
        self.assertEqual((vid["codec_name"],vid["pix_fmt"],vid["width"],vid["height"]),("h264","yuv420p",960,540))
        self.assertEqual((aud["codec_name"],aud["sample_rate"],aud["channels"]),("aac","44100",2))
        self.assertAlmostEqual(float(desc["format"]["duration"]),seconds(self.score),delta=.06)
        self.assertEqual(desc["format"]["tags"]["title"],self.score["title"])
        decoded = pcm_array(subprocess.check_output([encoder,"-v","error","-i",path,"-map","0:a:0",
                                                       "-f","s16le","-c:a","pcm_s16le","-"]))
        stride = 19
        n = min(len(decoded),len(self.raw))
        aa = self.raw[:n:stride]
        bb = decoded[:n:stride]
        dot = sum(x * y for x,y in zip(aa,bb))
        norm = math.sqrt(sum(x*x for x in aa) * sum(y*y for y in bb))
        corr = dot / norm
        peak = max(map(abs,decoded))/32768
        self.assertGreater(corr,.98)
        self.assertLess(peak,.95)
        print(f"MP4 {desc['format']['duration']}s / H.264 + AAC; sample correlation vs player {corr:.6f}; "
              f"AAC sample peak {20*math.log10(peak):.2f} dBFS.")


if __name__ == "__main__":
    unittest.main(verbosity=2)
