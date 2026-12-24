function st = session_scroll(st, back)
%SESSION_SCROLL Scroll the frozen waveform back through the history (FR-15).
%   ST = SESSION_SCROLL(ST, BACK) shows the window that ends BACK seconds
%   before the freeze moment. BACK is clamped to the stored history, so the
%   slider can never ask for data that no longer exists.
%
%   See also SESSION_FREEZE.

if ~st.freeze, return; end

dispS   = display_seconds(st.cfg);
maxBack = max(0, (st.freezePos - round(dispS * st.cfg.fs)) / st.cfg.fs);
maxBack = min(maxBack, st.cfg.history_s - dispS);
st.scrollBack = min(max(0, back), maxBack);
end
