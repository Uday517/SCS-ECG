function y = alarm_tone(priority, cfg)
%ALARM_TONE Waveform of the audible alarm for one priority (FR-09).
%   Y = ALARM_TONE(PRIORITY, CFG) returns a column vector in [-1, 1] at
%   CFG.audio_fs. Play it with SOUND(Y, CFG.audio_fs); stop it with
%   ALARM_AUDIO_STOP.
%
%   The pattern differs by priority so the sound alone carries the urgency
%   (colour is never the only cue, FR-09):
%     high   5 pulses at 960 Hz, 150 ms on / 100 ms off
%     medium 3 pulses at 660 Hz
%     low    2 pulses at 480 Hz
%   Each pulse is raised-cosine shaped, so the simulator's speakers do not
%   click at the edges. The pattern is modelled on the pulse conventions of
%   IEC 60601-1-8; it is a simulation, not a certified alarm sound.
%
%   See also ALARM_AUDIO_STEP, ALARM_AUDIO_STOP.

if nargin < 2 || isempty(cfg), cfg = config(); end
p = max(1, min(3, round(priority)));

fs    = cfg.audio_fs;
on    = cfg.audio_pulse_s(p);
off   = cfg.audio_gap_s(p);
count = cfg.audio_pulses(p);
f0    = cfg.audio_tone_hz(p);

nOn = round(on * fs);
nGap = round(off * fs);
tOn  = (0:nOn-1)' / fs;

% Raised-cosine envelope: no click at the start or the end of a pulse.
env = 0.5 - 0.5*cos(2*pi*(0:nOn-1)' / max(nOn-1, 1));
tone = env .* (sin(2*pi*f0*tOn) + 0.25*sin(4*pi*f0*tOn));

y = zeros(count * (nOn + nGap), 1);
for k = 0:count-1
    a = k * (nOn + nGap) + 1;
    y(a:a+nOn-1) = tone;
end

y = cfg.audio_level * y / max(abs(y));
end
