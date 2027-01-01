ffmpeg -v error -y  -i /home/user/game/assets/audio/musica_investigacao.ogg -i /home/user/game/assets/audio/musica_combate.ogg  -i /home/user/game/assets/audio/sfx/heartbeat.ogg -i /home/user/game/assets/audio/sfx/combat_start.ogg -i /home/user/game/assets/audio/sfx/blood_call.ogg -i /home/user/game/assets/audio/sfx/clue_found.ogg -i /home/user/game/assets/audio/sfx/door_open_iron.ogg -i /home/user/game/assets/audio/sfx/shot_pistol.ogg  -filter_complex "
[0:a]atrim=start=20:end=29.2,asetpts=PTS-STARTPTS,afade=t=in:d=2.5,afade=t=out:st=8.2:d=1,volume=0.55[a1];
[1:a]atrim=start=30:end=39,asetpts=PTS-STARTPTS,afade=t=in:d=0.3,afade=t=out:st=8.2:d=0.8,volume=0.6,adelay=10800:all=1[b1];
[0:a]atrim=start=60:end=76.4,asetpts=PTS-STARTPTS,afade=t=in:d=1.2,afade=t=out:st=15.2:d=1.2,volume=0.55,adelay=19800:all=1[a2];
[1:a]atrim=start=75:end=92.3,asetpts=PTS-STARTPTS,afade=t=in:d=2,afade=t=out:st=15.0:d=1,volume=0.65,adelay=36200:all=1[b2];
[2:a]volume=1.6,adelay=52200:all=1[h1];
[2:a]volume=1.8,adelay=52900:all=1[h2];
[4:a]volume=0.9,adelay=53000:all=1[bl];
[3:a]volume=0.9,adelay=10700:all=1[cs];
[5:a]adelay=21900:all=1[cl];
[6:a]volume=0.8,adelay=33200:all=1[dr];
[7:a]volume=0.8,adelay=13000:all=1[t1];
[7:a]volume=0.8,adelay=15200:all=1[t2];
[7:a]volume=0.8,adelay=17400:all=1[t3];
[a1][b1][a2][b2][h1][h2][bl][cs][cl][dr][t1][t2][t3]amix=inputs=13:normalize=0:duration=longest,apad=whole_dur=58.0,alimiter=limit=0.95,afade=t=out:st=56.8:d=1.2[m]" -map "[m]" -t 58.0 -c:a pcm_s16le audio.wav
