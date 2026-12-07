function st = session_freeze(st, tf)
%SESSION_FREEZE Freeze or resume the display (FR-15).
%   Alarms keep running while the display is frozen (Design Specification
%   section 9.1, state FROZEN); only the waveform and the scroll cursor stop.
%
%   See also SESSION_SCROLL.

if nargin < 2, tf = ~st.freeze; end

if tf && ~st.freeze
    st.freeze     = true;
    st.freezePos  = max(1, st.pos - 2);
    st.scrollBack = 0;
elseif ~tf
    st.freeze     = false;
    st.scrollBack = 0;
end
end
