// Preserve the rendered wind phase when normal speed resumes. Only valley
// scenery samples this clock. Player animation, UI and audio keep real time.
global uniform float valley_phase_delay;
#define GROVE_TIME (TIME - valley_phase_delay)
