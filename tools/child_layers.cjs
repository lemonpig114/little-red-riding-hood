// Run at repository root with Node 22+ after
// npm install --prefix exports/child_layers ag-psd@34.2.8 pngjs@7.0.0
const fs = require('node:fs')
const { PNG } = require('../exports/child_layers/node_modules/pngjs')
const psd = require('../exports/child_layers/node_modules/ag-psd')
const dir='art/red_hood/child/', out=dir+'rig_10/', W=1024,H=1536,N=W*H
fs.mkdirSync(out+'parts',{recursive:true})
function read(name){
 const img=PNG.sync.read(fs.readFileSync(dir+name+'.png'))
 if(img.width!==W||img.height!==H) throw Error(name)
 return img.data
}
const src=read('side_concept_10'), clean=read('rig_10/plates/clean'), sleeve=read('rig_10/plates/sleeve')
const layers=[], byName={}, owner=new Uint8Array(N), blank=()=>Buffer.alloc(N*4)
function part(name,x,y,parent=''){
 const z=layers.length, l={name,pivot:[x,y],parent,z,data:blank()}
 layers.push(l); byName[name]=l
 return l.data
}
// Back to front. L/R refer to the screen. Each pivot is in the source canvas.
part('cape_back',539,602,'mantle')
part('cape_tail',341,735,'cape_back')
part('hem_back',611,720,'skirt')
for(const s of ['R','L']){
 const left=s==='L'
 part('leg_'+s,left?480:610,1110,'waist')
 part('boot_'+s,left?430:596,1323,'leg_'+s)
}
part('sleeve_R',669,518,'bodice')
part('hand_R',776,864,'sleeve_R')
part('cuff_R',772,829,'sleeve_R')
part('bodice',623,688,'waist')
part('petticoat',612,895,'skirt')
part('flounce',618,840,'skirt')
part('skirt',620,711,'waist')
part('waist',619,702)
part('sleeve_L',514,522,'bodice')
part('hand_L',448,868,'sleeve_L')
part('cuff_L',453,831,'sleeve_L')
part('mantle',644,498,'bodice')
part('cape_R',675,531,'mantle')
part('cape_L',540,679,'mantle')
part('hood',595,438,'bodice')
part('face',597,427,'hood')
part('fringe',633,212,'face')
part('collar',606,466,'bodice')
part('bow',649,512,'collar')
part('brooch',650,512,'bow')
for(const s of ['R','L']){
 const [x,y]=s==='L'?[487,415]:[717,428]
 part('tail_'+s,x,y,'hood')
 part('ribbon_'+s,x,y,'tail_'+s)
}
// Integer scan lines in the reference pose. Never re-sample the visible paint.
function polygon(points,fn){
 const a=points.trim().split(/\s+/).map(p=>p.split(',').map(Number))
 for(let y=Math.min(...a.map(p=>p[1]));y<Math.max(...a.map(p=>p[1]));y++){
  const cuts=[]
  for(let j=0;j<a.length;j++){
   const [x1,y1]=a[j],[x2,y2]=a[(j+1)%a.length]
   if((y1>y)!==(y2>y))cuts.push(Math.round(x1+(y-y1)*(x2-x1)/(y2-y1)))
  }
  cuts.sort((a,b)=>a-b)
  for(let j=0;j<cuts.length;j+=2)for(let x=cuts[j];x<cuts[j+1];x++)fn(y*W+x,x,y)
 }
}
function mask(name,pts,test){
 const z=byName[name].z
 polygon(pts,(i,x,y)=>{if(!test||test(i*4,x,y))owner[i]=z})
}
const hair=(p,x,y)=>src[p]-src[p+1]<43 || src[p+1]>104 || (src[p]<94&&src[p+1]>42)

mask('cape_tail','0,632 373,726 345,801 345,844 312,859 247,882 210,924 199,967 158,982 99,1002 0,1074')
mask('sleeve_R','695,628 773,740 798,805 854,842 866,1002 771,965 715,785')
mask('hand_R','745,848 786,835 842,871 844,981 786,975 792,963 777,908')
mask('cuff_R','730,838 754,822 772,815 810,825 821,847 791,859 785,844 767,851 760,862 768,879 743,879')
mask('bodice','506,446 683,459 706,606 703,683 544,688 541,623')
mask('petticoat','237,1129 326,1041 619,923 806,1040 873,1199 201,1215')
mask('flounce','231,1106 293,988 629,822 806,980 871,1107 818,1120 797,1113 774,1117 789,1101 765,1058 747,1053 751,1075 707,1081 693,1065 663,1083 648,1085 637,1075 623,1078 633,1068 596,1069 561,1074 574,1094 532,1104 504,1104 480,1109 458,1107 448,1109 460,1080 430,1088 417,1116 373,1124 351,1118 328,1143 311,1171 239,1164')
mask('skirt','541,712 699,708 733,806 758,894 802,967 867,1022 823,1034 791,1007 753,1010 742,987 765,962 758,955 728,949 716,953 729,1016 704,990 686,993 669,989 638,1015 629,1015 641,932 626,925 609,933 594,932 575,951 544,949 521,957 505,978 475,982 453,999 417,1009 396,1006 359,1018 310,1013 268,1021 297,989 386,916 439,855 485,783')
mask('waist','544,679 592,677 701,681 704,722 613,718 543,723')
mask('sleeve_L','402,808 416,776 528,709 528,807 516,822 491,836 443,846 414,830 403,814')
mask('hand_L','437,841 478,849 467,880 472,907 462,953 454,955 451,927 444,943 444,956 453,973 447,982 423,966 411,956 407,929 413,912 429,879')
mask('cuff_L','399,861 431,824 455,817 483,825 500,866 490,877 467,877 473,855 438,848 431,876 412,874')
mask('mantle','267,674 314,454 509,423 681,446 716,502 742,586 787,657 764,680 717,631 695,598 629,609 594,631 577,646 520,669 491,675 458,691 430,690 389,707 355,700 310,724')
mask('cape_R','698,602 730,590 788,658 765,679 843,809 793,800 773,769 743,715 712,652')
mask('cape_L','81,1024 128,950 192,886 356,735 372,701 414,699 438,689 460,690 496,673 523,669 568,649 548,688 513,735 491,745 465,755 438,768 401,778 367,791 344,802 340,842 315,861 250,883 208,942 195,972 125,998 76,1056')
mask('hood','222,55 840,41 840,385 687,469 660,494 598,461 463,469 304,472')
mask('face','470,329 646,194 724,249 709,336 717,355 701,397 680,424 635,427 627,468 555,447 560,393 521,386')
mask('fringe','457,330 644,173 692,158 780,238 812,382 734,354 717,311 709,261 688,316 671,321 681,289 660,311 634,316 650,290 608,321 587,343 602,369 615,397 601,423 567,443 585,404 562,345 532,340 483,390')
mask('collar','541,441 582,443 626,459 637,441 669,455 649,498 611,473')
mask('bow','568,533 617,511 641,503 668,506 709,509 732,523 717,564 681,548 720,604 696,623 652,535 661,627 633,612 630,587 640,538 600,573')
mask('brooch','635,502 644,491 657,494 666,514 664,528 653,533 641,525')
mask('tail_L','259,479 414,467 485,415 508,435 539,498 526,542 474,542 424,590 470,560 456,614 421,612 437,637 421,653 371,652 252,651',hair)
mask('tail_R','691,445 747,408 916,426 916,623 756,620 725,506',hair)
mask('ribbon_L','420,447 464,422 440,427 436,403 445,400 486,408 519,405 540,412 531,433 501,425 533,464 521,475 487,421 431,454')
mask('ribbon_R','681,442 716,422 752,407 756,426 728,430 769,450 765,464 717,434 715,480 700,477 700,448 693,454')

// Registration fixes for the sleeve edges, cuff openings and bangs.
mask('face','574,338 598,324 623,309 656,300 679,321 708,299 707,346 685,368 609,387 598,358')
mask('fringe','570,322 592,283 635,264 645,284 613,307 594,321 589,345 607,377 613,400 600,418 599,398 584,367')
mask('hood','453,324 552,236 632,177 689,151 649,175 603,216 540,275 501,303 461,326',p=>src[p]-src[p+1]>38)
mask('sleeve_R','700,639 718,676 744,719 786,776 788,799 780,817 754,822 740,841 728,796 713,741 702,704')
mask('skirt','742,853 768,908 785,943 805,977 788,972 756,919')
mask('cape_back','795,972 819,980 857,1007 859,899 832,904 821,964 804,964 798,970')
mask('cape_back','702,646 733,699 783,765 774,760 737,710 717,680',p=>src[p]-src[p+1]>34)
mask('cape_back','513,704 533,702 533,803 518,821 527,803 532,727 523,730',p=>src[p+1]<72)
mask('sleeve_L','403,806 414,777 460,764 508,739 532,711 527,808 502,828 438,827',p=>src[p+1]>104)
mask('cape_back','399,800 414,777 460,764 508,739 532,711 527,808 502,828 438,827',p=>src[p+1]<55)
mask('cape_L','397,778 470,754 515,737 531,715 507,745 443,771 401,785',p=>src[p]-src[p+1]>37)
mask('mantle','380,457 429,455 415,479 357,480',p=>src[p]-src[p+1]>38)
mask('tail_R','749,431 805,425 832,482 798,495 765,474')
mask('tail_L','319,560 374,578 397,632 440,654 374,651 270,642', (p,x,y)=>src[p+1]>96||x<383)
mask('tail_L','370,472 406,467 453,440 434,470 394,486',p=>src[p+1]>90)

mask('hand_R','754,862 787,844 818,893 839,916 844,982 799,969 788,956 783,938 765,904 769,894')
mask('hand_R','783,918 810,938 836,996 806,971 795,956',p=>src[p+1]>72)
mask('cuff_R','749,879 738,837 756,823 775,816 808,832 805,845 791,858 784,845 756,861 762,875')
mask('cape_back','694,644 716,680 752,742 779,774 801,798 782,761 741,690 705,634',p=>src[p]-src[p+1]>32)
mask('sleeve_R','704,649 715,678 743,731 788,782 782,816 748,829 740,841 724,787 705,701',p=>src[p+1]>81)
mask('skirt','738,841 765,907 799,960 803,975 754,945',p=>src[p+1]<71&&src[p]-src[p+1]<22)
mask('hand_R','756,863 781,851 832,917 849,978 811,972 795,959 773,925',p=>src[p]-src[p+1]>22||src[p+1]>80)
mask('ribbon_R','707,428 725,425 770,450 766,464 723,435')
mask('tail_R','703,455 742,480 764,507 769,522 741,503 719,486')
mask('sleeve_L','402,807 420,777 466,761 506,742 533,712 527,807 485,834 439,821 415,830',p=>src[p+1]>75)
mask('cape_L','398,778 439,768 478,751 502,744 532,711 531,725 494,756 413,784',p=>src[p]-src[p+1]>31)
mask('tail_L','335,461 402,465 424,461 410,473 360,489',p=>src[p+1]>84)

mask('cape_R','704,620 751,628 811,753 802,802 782,791 747,728 717,669')
mask('sleeve_R','707,637 718,670 735,702 750,737 787,783 787,800 781,816 748,828 738,842 721,783 706,730 700,684')
mask('skirt','698,718 716,765 730,812 746,868 767,919 783,945 787,959 767,955 691,793')
mask('cuff_R','739,840 754,823 775,815 808,829 806,843 788,854 785,845 763,856 760,862 766,874 748,879')
mask('hand_R','761,861 787,845 838,912 837,974 803,970 789,951 779,919 770,902')
mask('sleeve_L','401,809 414,777 448,765 483,752 508,741 533,711 529,809 503,829 484,836 460,825 427,833')
mask('cuff_L','400,861 431,824 455,817 483,825 500,866 490,877 467,877 473,855 438,848 431,876 412,874')
mask('cape_L','307,706 401,683 490,664 544,654 567,653 541,701 512,736 493,746 472,751 446,764 405,777 392,783 357,793 341,804 339,834 333,849 313,861 260,880 241,891 202,964 189,975 119,995 83,1029 95,975 167,912 255,818 370,700')
mask('mantle','288,672 354,652 528,576 576,647 547,656 520,672 494,673 473,687 454,691 435,690 389,707 354,701 312,719')
mask('cape_tail','24,731 342,723 304,779 237,850 172,905 26,948')
mask('cape_L','84,1026 122,961 203,876 266,819 367,714 385,736 281,851 245,888 198,968 114,999')
const legL=read('split_10/leg_left'), legR=read('split_10/leg_right'), back=read('split_10/underskirt')
function copy(d,p,s,q=p){d.writeUInt32LE(s.readUInt32LE(q),p)}
for(let i=0;i<N;i++){
 const p=i*4, x=i%W, y=Math.floor(i/W)
 if(y>=1050){
  const s=x<535?'L':'R', leg=x<535?legL:legR
  if(leg[p+3]>6){
   const boot=y>=(x<535?1295+Math.max(0,x-401)*.18:1297+Math.min(10,Math.max(0,x-555)*.16))
   const l=byName[(boot?'boot_':'leg_')+s]
   if(y>=1197||leg.readUInt32LE(p)===src.readUInt32LE(p))owner[i]=l.z
   else if(src[p+3]>245&&owner[i]>l.z)copy(l.data,p,leg)
   if(boot&&y<1340&&src[p+3]>245)copy(byName['leg_'+s].data,p,src,(1285*W+x)*4)
  }
  if(back[p+3]>5&&src[p+3]>245)copy(byName.hem_back.data,p,back)
 }
 if(y>1196&&owner[i]===0)owner[i]=byName[(y>1325?'boot_':'leg_')+(x<535?'L':'R')].z
 if(src[p+3]>4)copy(layers[owner[i]].data,p,src)
}
// Only the exposed pixels of the original own the top of the stack.
// Secondary drawings fill occlusions on lower layers.
function patch(name,points,s,where=()=>true,at=(x,y)=>y*W+x){
 const l=byName[name]
 polygon(points,(i,x,y)=>{
  if(owner[i]<=l.z||src[4*i+3]<246||!where(x,y,owner[i]))return
  const q=at(x,y)*4
  if(s[q+3]>18)copy(l.data,4*i,s,q)
 })
}
const box=(a,b,c,d)=>a+','+b+' '+c+','+b+' '+c+','+d+' '+a+','+d
const covers=(...names)=>{const zs=names.map(n=>byName[n].z);return (x,y,z)=>zs.includes(z)}
const hairCover=covers('tail_L','tail_R','ribbon_L','ribbon_R')
patch('hood',box(350,370,786,473),clean,hairCover)
patch('mantle','350,642 455,480 520,447 700,462 766,614 681,565 572,615 423,666',clean,hairCover)
patch('cape_back','314,991 414,752 514,637 720,592 788,791 804,928 694,821 575,712 465,852',clean,(x,y)=>clean[4*(y*W+x)]-clean[4*(y*W+x)+1]>24)
patch('skirt','278,1002 552,718 690,716 828,989 614,897 440,993',clean,covers('hand_L','cuff_L','sleeve_L'))
patch('skirt','371,952 488,808 529,831 465,989 421,997',clean,covers('hand_L','cuff_L','sleeve_L'))
patch('bodice','517,483 650,463 683,502 700,668 681,689 560,690 532,641',sleeve)
patch('sleeve_L','402,806 429,670 469,555 485,500 513,483 541,496 558,532 552,582 529,654 521,808 481,845 418,831',sleeve)
patch('sleeve_R','656,493 696,498 716,591 747,680 799,780 781,839 730,845 692,683 682,544',sleeve,(x,y)=>sleeve[(y*W+x)*4+1]>105)
patch('hand_L','438,830 470,838 467,886 433,881',src,()=>true,(x,y)=>W*877+Math.max(435,Math.min(x,464)))
patch('hand_R','753,838 781,829 790,860 769,876',src,()=>true,(x,y)=>W*867+Math.max(769,Math.min(792,x+8)))
patch('bow',box(631,490,675,543),src,covers('brooch'),(x,y)=>W*537+602+(x-630)%20)
patch('petticoat','321,1100 450,1000 587,918 762,976 806,1097 703,1127 557,1143 324,1150',src,covers('flounce'),(x,y)=>W*(1102+y%33)+472+x%65)
patch('flounce','296,1005 405,947 617,873 755,923 808,1009 566,1022 371,1082',src,covers('skirt'),(x,y)=>W*(980+y%31)+535+x%68)
patch('skirt',box(546,697,699,725),src,covers('waist'),(x,y)=>W*(724+y%12)+x)
const cape=read('rig_10/plates/cape')
patch('cape_back','98,1014 320,801 541,587 684,550 776,765 801,915 753,1039 581,1085 319,1032 202,1002',cape)
patch('mantle','512,480 636,464 699,484 736,587 690,553 654,524 627,591 544,630',cape)
patch('cape_L','338,764 488,627 572,605 550,685 398,754',cape)
patch('face','523,328 610,232 685,228 709,282 708,328 684,339 612,369 566,382',src,()=>true,(x,y)=>W*(354+Math.floor((y-228)*.18))+615+Math.floor((x-523)*.37))
// The left sleeve is shaded by the outer cape. Use only ivory material for the hidden extension.
patch('sleeve_L','433,697 455,605 486,513 511,487 541,500 553,560 525,679 520,788 421,795',sleeve,()=>true,(x,y)=>W*y+Math.min(x,y>638?515:535))
patch('sleeve_R','618,548 655,502 682,500 708,547 715,584 746,681 783,775 768,822 730,829 648,633',sleeve,()=>true,(x,y)=>W*(y+10)+Math.round(520-(y-500)*.22+(x-(660+(y-500)*.34))*.4))
patch('hood','458,334 522,271 646,181 698,169 741,263 725,361 660,435 542,439 469,399',clean)
patch('hood','417,433 497,398 543,407 540,453 449,457',clean,hairCover)
patch('skirt','276,1010 401,902 454,834 552,718 620,721 471,968 397,1001',clean,covers('hand_L','cuff_L','sleeve_L'))
// Blend complete folds across the finger gaps. Feather *inside* the skirt only.
function feather(name,cx,cy,rx,ry,plate){
 const l=byName[name]
 polygon(box(cx-rx,cy-ry,cx+rx,cy+ry),(i,x,y)=>{
  const p=i*4
  if(owner[i]!==l.z||plate[p+3]<245||src[p+3]<245)return
  const f=Math.min(1,Math.max(0,4*(1-Math.hypot((x-cx)/rx,(y-cy)/ry))))
  for(let j=0;j<3;j++)l.data[p+j]=Math.round((1-f)*src[p+j]+f*plate[p+j])
 })
}
feather('skirt',448,941,17,39,clean)

for(let i=0;i<N;i++){
 const p=i*4,x=i%W,y=Math.floor(i/W),z=owner[i]
 if(src[p+3]<246)continue
 if(x>=360&&x<=534&&y>=467&&y<650&&hairCover(x,y,z)){
  const l=byName.mantle.data
  if(clean[p+3]>80)copy(l,p,clean)
  
 }
 if(x>=385&&x<=536&&y>=740&&y<=990&&covers('hand_L','sleeve_L','cuff_L')(x,y,z)){
  const layer=(clean[p]-clean[p+1]>21||x<422&&y<861)?'cape_back':'skirt'
  copy(byName[layer].data,p,clean)
 }
}

// Reconstruct sleeves past their visible outlines, underneath the mantle.
const fillArm=(name,poly,mid,scale)=>{
 const l=byName[name]
 polygon(poly,(i,x,y)=>{
  const p=i*4
  if(owner[i]<=l.z||src[p+3]<246)return
  const cx=mid(y)
  const sy=Math.min(y,799)
  const u= Math.max(-42,Math.min(42,(x-cx)*scale))
  const sx=Math.round((sy<585?515:515-(sy-585)*.31)+u)
  copy(l.data,p,sleeve,4*(sy*W+sx))
 })
}
fillArm('sleeve_R','633,528 657,497 684,503 704,542 718,593 746,677 784,760 786,809 781,827 744,850 696,774 657,656',y=>670+(y-500)*.27,.7)
fillArm('sleeve_L','404,807 421,697 452,621 473,544 493,493 525,487 551,510 558,563 534,635 530,726 527,794 480,819',y=>514-(y-540)*.19,.72)
patch('face','546,341 581,315 602,334 614,390 587,423 561,391',src,()=>true,(x,y)=>W*(355+Math.floor((y-315)*.25))+618+x%37)
// Small overlap behind the hair ties so the curls rotate without a transparent notch.
for(const [name,pts] of [['tail_L','471,416 495,410 522,464 450,465'],['tail_R','711,424 727,424 777,466 730,475 705,451']]){
 patch(name,pts,src,()=>true,(x,y)=>W*(472+y%22)+(x<600?448:730)+x%22)
}
function keepLargest(name,limit){
 const d=byName[name].data,seen=new Uint8Array(N)
 for(let i=0;i<N;i++)if(!seen[i]&&d[i*4+3]){
  const region=[i];seen[i]=1
  for(let j=0;j<region.length;j++){
   const p=region[j]
   for(const k of [p-1,p+1,p-W,p+W])if(!seen[k]&&d[k*4+3]){seen[k]=1;region.push(k)}
  }
  if(region.length<limit)for(const k of region){
   if(owner[k]===byName[name].z&&src[4*k+3]>20)continue
   d.writeUInt32LE(0,k*4)
  }
 }
}
for(const name of ['cape_back','sleeve_R','sleeve_L','tail_L','tail_R'])keepLargest(name,60)

function under(name,coords,texture,uv){
 const l=byName[name]
 polygon(coords,(i,x,y)=>{
  if(owner[i]<=l.z||src[i*4+3]<253)return
  const q=4*uv(x,y)
  if(texture[q+3]>249)copy(l.data,i*4,texture,q)
 })
}
under('sleeve_L','403,808 425,682 518,678 532,706 528,791 463,789',sleeve,(x,y)=>y*W+Math.min(517,x+6))
under('sleeve_R','676,596 711,579 749,683 792,778 782,808 714,768',sleeve,(x,y)=>y*W+Math.round(496-(y-600)*.32+(x-708-(y-600)*.29)*.7))
under('cape_back','180,897 345,728 388,728 339,821 238,918',cape,(x,y)=>W*(y+52)+x+42)
under('cape_back','706,651 754,725 789,799 788,822 734,812',cape,(x,y)=>W*y+x-28)
under('cape_L','337,747 396,684 522,640 565,649 519,697',cape,(x,y)=>W*(y+23)+x)
under('skirt','377,918 460,849 543,741 539,838 485,931 419,966',clean,(x,y)=>W*y+x)
under('mantle','425,474 468,450 520,448 539,509 481,563 390,626',clean,(x,y)=>W*y+x)
for(let i=0;i<N;i++){
 const p=i*4,x=i%W,y=Math.floor(i/W),z=owner[i]
 if(x>=352&&x<=532&&y>477&&y<650){
  // Shift the replacement outer contour onto the left edge of the original cloak.
  const q=4*(y*W+x+Math.round(Math.max(0,y-510)*.21))
  if(hairCover(x,y,z)||z===0||z===18){
   if(x<443&&y>526&&x<445-(y-526)*.62){
    if(z===0||z===18)layers[z].data.writeUInt32LE(0,p)
    if(z===29&&src[p]-src[p+1]>32&&src[p+1]<96)layers[z].data.writeUInt32LE(0,p)
    if(clean[q+3]>8)copy(byName.mantle.data,p,clean,q)
    else byName.mantle.data.writeUInt32LE(0,p)
   }
  }
 }
 if(z===0&&x>691&&y<523)layers[0].data.writeUInt32LE(0,p)
 if(z===0&&y<632&&x<395)layers[0].data.writeUInt32LE(0,p)
 if(z===0&&y>730&&x>710&&y<837&&src[p+1]>99)layers[0].data.writeUInt32LE(0,p)
 if(src[p+3]<250){
  for(const l of layers)if(l.z<z&&l.data[p+3]>0&&!(l.name==='mantle'&&x<443&&y<650))l.data.writeUInt32LE(0,p)
 }
}

// Replace continuous regions behind moving silhouettes, including transparent
// gaps between curls that must now reveal the fabric underneath.
for(let y=428;y<990;y++)for(let x=290;x<846;x++){
 const i=y*W+x,p=i*4,z=owner[i]
 const m=byName.mantle.data,backing=byName.cape_back.data
 if(x<538&&y>=457&&y<654&&x<555-(y-457)*.54){
  const q=4*(W*y+x)
  const t=byName.tail_L.data
  if(z===29&&t[p]-t[p+1]>30&&t[p+1]<110)t.writeUInt32LE(0,p)
  if(y>631&&x<430&&src[p+1]>97&&src[p]-src[p+1]<32&&src[p+3]>6)copy(t,p,src)
  if(y>=476||x<433){
   backing.writeUInt32LE(0,p)
   if(clean[q+3]>8)copy(m,p,clean,q)
   else m.writeUInt32LE(0,p)
  }
 }
 if(x>688&&x<833&&y>621&&y<943){
   const cut=700+Math.max(0,y-719)*.40
   if(x>cut&&x<832&&y<942){
    backing.writeUInt32LE(0,p)
    const q=4*(y*W+Math.round(660+(x-700)*.9))
    if(x<Math.min(779,701+(y-633)*.55,773-(y-790)*.68)&&cape[q+3]>220&&src[p+3]>244&&x>cut+1)copy(backing,p,cape,q)
   }
 }
 if(x>365&&x<548&&y>733&&y<990){
  const onTop=byName.skirt.data
  const amt=Math.min(1,Math.max(0,(1-Math.hypot((x-451)/73,(y-895)/117))*4))
  if(amt>0&&src[p+3]>245&&clean[p+3]>245&&(z===0||z===13||z===15||z===16||z===17)){
   const base=z<=13?src:clean
   const d=clean[p]-clean[p+1]>23?backing:onTop
   if(d===backing)onTop.writeUInt32LE(0,p)
   for(let c=0;c<4;c++)d[p+c]=Math.round(base[p+c]*(1-amt)+clean[p+c]*amt)
  }
 }
}
// Extra backing underneath the lifted free end of the cape.
patch('cape_tail','134,886 343,723 405,730 270,868 173,906',src,()=>true,(x,y)=>(y-16)*W+x-29)

for(let y=478;y<980;y++)for(let x=320;x<839;x++){
 const i=y*W+x,p=i*4,z=owner[i]
 if(y>624&&y<733&&x>=702&&x<=762&&z===7&&x>707+(y-636)*.38) {
  if(src[p]-src[p+1]>25||src[p+1]<45){
   copy(byName.cape_R.data,p,src)
   copy(byName.sleeve_R.data,p,sleeve,(W*y+Math.round(485-(y-630)*.38))*4)
  }
 }
 if(y>868&&y<941&&x>762&&x<785+(y-913)*.39&&z===8&&src[p]-src[p+1]<22&&src[p+1]<93){
  copy(byName.skirt.data,p,src)
  byName.hand_R.data.writeUInt32LE(0,p)
 }
 if(x>526&&x<542&&y>710&&y<805&&z<15&&src[p+3]>246&&src[p+1]>110){
   copy(byName.sleeve_L.data,p,src)
   copy(layers[z].data,p,clean)
 }
 if(y>485&&y<619&&x>714&&z===29)byName.tail_L.data.writeUInt32LE(0,p)
 if(x>710&&y>498&&y<615&&z===27&&src[p]-src[p+1]>33)byName.tail_R.data.writeUInt32LE(0,p)
}

for(let y=615;y<898;y++)for(let x=374;x<814;x++){
 const i=y*W+x,p=i*4
 if(x>690&&y>699&&x>699+(y-718)*.39&&y<898){
  const b=byName.cape_back.data
  if(x>Math.min(782,772-(y-790)*.7))b.writeUInt32LE(0,p)
  else if(src[p+3]>249&&owner[i]>0)copy(b,p,cape,4*(W*y+Math.round(649+(x-700)*.79)))
 }
 if(x>725&&x<789&&y>676&&y<773&&x<749+(y-676)*.55&&byName.cape_R.data[p+3]&&src[p+3]>249){
  copy(byName.sleeve_R.data,p,sleeve,4*(W*y+Math.round(494-(y-676)*.44+(x-740)*.4)))
 }
 if(x>401&&x<528&&y>666&&y<782&&owner[i]===20&&src[p+3]>249){
  copy(byName.sleeve_L.data,p,sleeve,4*(W*y+Math.min(514,x+17)))
 }
 if(x>=386&&x<542&&y>=728&&y<876&&[0,13,15,16,17].includes(owner[i])&&src[p+3]>245&&clean[p+3]>245){
  const d=clean[p]-clean[p+1]>21?byName.cape_back.data:byName.skirt.data
  if(d!==byName.skirt.data)byName.skirt.data.writeUInt32LE(0,p)
  const w=Math.min(1,(x-386)/28,(542-x)/14,(y-728)/18,(876-y)/16)
  if(owner[i]>=15)copy(d,p,clean)
  else for(let c=0;c<4;c++)d[p+c]=Math.round(src[p+c]*(1-w)+w*clean[p+c])
 }
}

for(let y=520;y<930;y++)for(let x=310;x<838;x++){
 const i=y*W+x,p=i*4
 const L=byName.sleeve_L.data,R=byName.sleeve_R.data
 if(x>=395&&x<=555&&y<=795&&owner[i]>15&&src[p+3]>245){
  const left=y<640?475-(y-520)*.31:438-(y-640)*.23
  const right=y<640?550:532
  if(x<left||x>right)L.writeUInt32LE(0,p)
  else{
   const sx=Math.round((y<640?481-(y-520)*.29:446-(y-640)*.35)+(x-left)/(right-left)*(y<640?51:71+(y-640)*.27))
   if(sleeve[(y*W+sx)*4+3]>225)copy(L,p,sleeve,(y*W+sx)*4)
  }
 }
 if(x>=653&&y<818&&owner[i]>7&&src[p+3]>245){
  const right=700+(y-520)*.31
  const left=right-94
  if(x>=left&&x<right){
   const sx=Math.round(494-(y-570)*.23+(x-(right-47))*.60)
   copy(R,p,sleeve,(y*W+sx)*4)
  } else if(x>=right)R.writeUInt32LE(0,p)
 }
 if(x>769&&y>878&&y<928&&x<776+(y-899)*.55&&byName.hand_R.data[p+3]&&src[p+1]<134)byName.hand_R.data.writeUInt32LE(0,p)
 if(y>595&&x>753&&y<615&&byName.tail_R.data[p+1]<90)byName.tail_R.data.writeUInt32LE(0,p)
}
patch('cape_tail','306,732 371,701 397,720 352,775',cape,(x,y)=>true,(x,y)=>W*(y+43)+x-77)

// Finish the underarm curve and seat the skirt slivers on the fixed hem.
polygon('610,482 806,482 806,910 610,910',(i,x,y)=>{
 const p=4*i,z=owner[i],d=byName.sleeve_R.data
 const left=y<675?637+(y-495)*.21:675+(y-675)*.47
 const right=y<670?677+(y-495)*.23:717+(y-670)*.58
 if(z>7&&(x<left||x>right||y>840))d.writeUInt32LE(0,p)
 if(z>7&&x>=left&&x<=right&&y>509&&y<821&&src[p+3]>249){
  const sx=Math.round(513-(y-540)*.23+((x-left)/(right-left)-.5)*58)
  copy(d,p,sleeve,4*(W*y+sx))
 }
 if(z===7&&y>=875){
  copy(byName.skirt.data,p,src)
  d.writeUInt32LE(0,p)
 }
})
polygon('747,875 766,875 769,882 769,894 772,903 777,913 785,923 789,938 752,903',(i,x,y)=>{
 const p=i*4
 byName.hand_R.data.writeUInt32LE(0,p)
 if(src[p+3]>6)copy(byName.skirt.data,p,src)
})
for(const l of layers.filter(l=>l.name.startsWith('leg_'))){
 polygon(box(330,1050,710,1341),(i,x,y)=>{
  const p=i*4
  if(!l.data[p+3])return
  if(y<1202&&((l.name==='leg_R'&&x>649)||(l.name==='leg_L'&&x>510&&y>1190))){
   copy(byName.hem_back.data,p,src)
   l.data.writeUInt32LE(0,p)
  }
 })
}

// Preserve the original expression in independent overlays, using a small
// cheek sample for the skin underneath. These are not alternate expressions.
for(const [id,x,y,poly] of [
 ['eye_L',636,327,'604,329 615,314 630,303 643,299 657,301 664,317 660,342 648,353 625,349'],
 ['eye_R',701,329,'686,310 700,300 708,301 710,325 708,347 695,350 686,338'],
 ['mouth',682,386,'665,378 681,376 698,378 697,391 681,396 666,390']
]){
 const item=part(id,x,y,'face')
 polygon(poly,(i,u,v)=>{
  const p=i*4
  if(owner[i]!==byName.face.z)return
  const sx=id==='mouth'?u-6:Math.round(650+(u-x)*.55)
  const sy=id==='mouth'?v-17:Math.round(367+(v-y)*.24)
  copy(item,p,src)
  copy(byName.face.data,p,src,(sy*W+sx)*4)
 })
}
const rect=(data)=>{
 let x0=W,x1=0,y0=H,y1=0
 for(let i=0;i<N;i++)if(data[i*4+3]){
  const x=i%W,y=Math.floor(i/W)
  x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,y);y1=Math.max(y1,y)
 }
 return [x0,y0,x1-x0+1,y1-y0+1]
}
const save=(file,data,width=W,height=H)=>fs.writeFileSync(out+file+'.png',PNG.sync.write({width,height,data}))
const crop=(data,[x,y,w,h])=>{
 const d=Buffer.alloc(w*h*4)
 for(let r=0;r<h;r++)data.copy(d,r*w*4,((y+r)*W+x)*4,((y+r)*W+x+w)*4)
 return {width:w,height:h,data:d}
}
function over(d,p,s,q){
 const a=s[q+3]/255,b=(d[p+3]/255)*(1-a)
 if(!a)return
 for(let j=0;j<3;j++)d[p+j]=Math.round((s[q+j]*a+d[p+j]*b)/(a+b))
 d[p+3]=Math.round(255*(a+b))
}
function render(turns={},hide=[]){
 const d=blank()
 for(const l of layers){
  if(hide.includes(l.name))continue
  const [a,b]=l.name.match(/^(hand|cuff)_/)?byName[l.parent].pivot:l.pivot,[x,y,w,h]=l.rect
  const t=-(turns[l.name]||turns[l.parent]||0)*Math.PI/180,c=Math.cos(t),s=Math.sin(t)
  const pad=t?200:0
  for(let r=Math.max(0,y-pad);r<Math.min(H,y+h+pad);r++)
   for(let k=Math.max(0,x-pad);k<Math.min(W,x+w+pad);k++){
    const u=Math.round((k-a)*c-(r-b)*s+a),v=Math.round((k-a)*s+(r-b)*c+b)
    if(u<0||u>=W||v<0||v>=H)continue
    const p=(r*W+k)*4
    if(!t){over(d,p,l.data,(v*W+u)*4);continue}
    const fx=(k-a)*c-(r-b)*s+a,fy=(k-a)*s+(r-b)*c+b
    const X=Math.floor(fx),Y=Math.floor(fy),dx=fx-X,dy=fy-Y
    if(X<0||X>=W-1||Y<0||Y>=H-1)continue
    let alpha=0,red=0,green=0,blue=0
    for(let m=0;m<4;m++){
     const q=((Y+(m>>1))*W+X+(m&1))*4
     const w=(m&1?dx:1-dx)*(m&2?dy:1-dy)*l.data[q+3]
     alpha+=w;red+=l.data[q]*w;green+=l.data[q+1]*w;blue+=l.data[q+2]*w
    }
    if(alpha>.5)over(d,p,[red/alpha,green/alpha,blue/alpha,alpha],0)
   }
 }
 return d
}
const manifest=[],children=[]
for(const l of layers){
 const {data,...meta}=l
 meta.rect=l.rect=rect(data)
 const [left,top]=l.rect
 const img=crop(data,l.rect)
 const file='parts/'+String(l.z).padStart(2,'0')+'_'+l.name
 save(file,img.data,img.width,img.height)
 manifest.push({...meta,file:file+'.png'})
 children.push({name:l.name,left,top,imageData:img})
}
fs.writeFileSync(out+'parts.json',JSON.stringify({canvas:[W,H],layers:manifest},null,2))
const merged=render()
let max=0,bad=0
for(let p=0;p<merged.length;p+=4){
 const err=Math.max(...[0,1,2].map(j=>Math.abs(merged[p+j]*merged[p+3]-src[p+j]*src[p+3])/255),Math.abs(merged[p+3]-src[p+3]))
 if(err>5)bad++
 max=Math.max(max,err)
}
console.log({max,bad})
if(bad>26000)throw Error('Unexpected composite drift')
save('assembled',merged)
save('without_arms_hair',render({},layers.filter(l=>/^(hand|sleeve|cuff|tail|ribbon)_/.test(l.name)).map(l=>l.name)))
const pose=render({tail_L:15,tail_R:-14,ribbon_L:15,ribbon_R:-14,sleeve_L:14,sleeve_R:-12,cape_tail:4})
save('swing',pose)
fs.mkdirSync('exports/child_layers',{recursive:true})
for(const [label,d] of Object.entries({pose,merged})){
 const tile=crop(d,[265,388,650,620])
 fs.writeFileSync('exports/child_layers/'+label+'.png',PNG.sync.write(tile))
}
psd.initializeCanvas(()=>{throw Error('Unexpected canvas')},(width,height)=>({width,height,data:new Uint8ClampedArray(width*height*4)}))
const buf=psd.writePsdBuffer({width:W,height:H,children,imageData:{width:W,height:H,data:merged}},{noBackground:true})
fs.writeFileSync(out+'child.psd',buf)
const result=psd.readPsd(buf,{useImageData:true})
console.log('PSD layers', result.children.length)
if(result.children.length!==layers.length)throw Error('Layer count mismatch')
for(let k=0;k<children.length;k++){
 const l=children[k],r=result.children[k]
 if(l.name!==r.name||l.left!==r.left||l.top!==r.top||!l.imageData.data.equals(Buffer.from(r.imageData.data)))throw Error('PSD '+l.name)
}

