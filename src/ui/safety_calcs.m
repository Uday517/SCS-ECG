function R = safety_calcs(verbose)
%SAFETY_CALCS  All calculations of the Safety Analysis document.
%   R = safety_calcs(true) prints a summary and returns a struct.
    if nargin < 1, verbose = true; end

    % --- Section 6.2: PFDavg (1oo1 with diagnostics, proof test) ---------
    lamD = 5e-6; DC = 0.90; MTTR = 4;
    R.pfd_monthly = pfd_1oo1(lamD, DC, 720,  MTTR);
    R.pfd_yearly  = pfd_1oo1(lamD, DC, 8760, MTTR);
    R.pfd_noDC_monthly = pfd_1oo1(lamD, 0, 720,  MTTR);
    R.pfd_noDC_yearly  = pfd_1oo1(lamD, 0, 8760, MTTR);

    % --- Section 5.2: LOPA ------------------------------------------------
    f = 0.1; p = 0.5; Rt = 1e-4;
    R.R0 = f*p;  R.RRF = R.R0/Rt;  R.target_pfd = 1/R.RRF;
    R.target_pfd_1e5 = 1/((f*p)/1e-5);

    % --- Section 6.4: fault tree (OR of six basic events) -----------------
    P = [5e-4 2e-4 3e-4 1e-4 2e-4 1e-4];
    R.fta_sum   = sum(P);
    R.fta_exact = 1 - prod(1 - P);
    R.fta_B1x2  = sum([1e-3 P(2:end)]);
    R.fta_B5    = sum([P(1:4) 1e-3 P(6)]);
    R.fta_B3    = sum([P(1:2) 1e-3 P(4:6)]);

    % --- Section 9.2: function points -------------------------------------
    R.ufp = 4*10 + 1*7 + 11*4 + 9*5 + 2*4;                 % 144
    gsc   = [2 3 3 2 3 3 3 3 2 1 2 3 0 0];                 % 14 GSCs
    R.vaf = 0.65 + 0.01*sum(gsc);
    R.afp = round(R.ufp*R.vaf);                            % 137
    R.hours_fp = R.afp*3.5;

    % --- Section 9.5: COCOMO II early design ------------------------------
    sf  = [4.96 2.48 3.72 3.72 4.96];
    em  = [1.19 1.00 1.00 1.19 1.13 1.00 0.94];
    R.cocomo = cocomo2(R.afp*25/1000, sf, em);

    % --- Section A.5: event tree ------------------------------------------
    R.eta_ok = (1-R.fta_sum)*0.90*0.95;

    if verbose, print_summary(R); end
end

function pfd = pfd_1oo1(lamD, DC, T1, MTTR)
    pfd = lamD*(1-DC)*(T1/2 + MTTR);
end

function c = cocomo2(ksloc, sf, em)
    B = 0.91 + 0.01*sum(sf);
    c.B  = B;
    c.PM = 2.94 * ksloc^B * prod(em);
    c.hours = c.PM*152;
    c.TDEV = 3.67 * c.PM^(0.28 + 0.2*(B-0.91));
end

function print_summary(R)
    fprintf('PFDavg monthly proof test : %.3g\n', R.pfd_monthly);
    fprintf('PFDavg yearly  proof test : %.3g\n', R.pfd_yearly);
    fprintf('PFDavg no diagnostics     : %.3g (monthly), %.3g (yearly)\n', R.pfd_noDC_monthly, R.pfd_noDC_yearly);
    fprintf('LOPA: R0=%.3g  RRF=%.0f  target PFD=%.3g  (at 1e-5: %.3g)\n', R.R0, R.RRF, R.target_pfd, R.target_pfd_1e5);
    fprintf('FTA : sum=%.4g exact=%.6g\n', R.fta_sum, R.fta_exact);
    fprintf('FP  : UFP=%d VAF=%.2f AFP=%d hours=%.1f\n', R.ufp, R.vaf, R.afp, R.hours_fp);
    fprintf('COCOMO II: B=%.3f PM=%.1f hours=%.0f TDEV=%.1f months\n', R.cocomo.B, R.cocomo.PM, R.cocomo.hours, R.cocomo.TDEV);
    fprintf('ETA : P(alarm->response->treatment)=%.3f\n', R.eta_ok);
end
