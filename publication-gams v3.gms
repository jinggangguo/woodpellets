$Title Wood Pellet Market Restructuring under the European Union Deforestation Regulation


$onEolCom
$eolCom #

*---------------------------------------------------------------------------
* Solver and Display Options
*---------------------------------------------------------------------------
Option NLP = SNOPT;
Option MCP = PATH;
Option Seed = 113221;
Option decimals = 4;
Option limRow = 0, limCol = 0, solPrint = off;

*===========================================================================
* SETS
*===========================================================================
Sets
    i regions /
        CHN     'China'
        US_NE   'US Northeast'
        US_NC   'US North Central'
        US_SE   'US Southeast'
        US_SC   'US South Central'
        US_RM   'US Rocky Mountain'
        US_PC   'US Pacific'
        GBR     'United Kingdom'
        CAN     'Canada'
        RUS     'Russia'
        JPN     'Japan'
        VNM     'Vietnam'
        EU      'European Union'
        ROW     'Rest of World'
    /

    US(i) 'US subregions' / US_NE, US_NC, US_SE, US_SC, US_RM, US_PC /

    EU_set(i) 'EU-regulated destination markets' / GBR, EU /

    sim 'Monte Carlo simulations' / 1*1000 /
* Note: Reduce to /1*200/ for faster development runs.

    year / 2020*2030 /

    scenario 'EUDR implementation scenarios' /
        Base          'No EUDR regulation (counterfactual)'
        EUDR_Base     'EU-only, static 30pct compliance cost'
        EUDR_Plus     'EU and UK, static 30pct compliance cost'
        EUDR_Base_Dyn 'EU-only, 30pct to 50pct escalating 2026-2030'
        EUDR_Plus_Dyn 'EU and UK, 30pct to 50pct escalating 2026-2030'
    /;

alias(i, i2, j, j2, k, m);
alias(sim, sim2);
alias(year, year2);

*===========================================================================
* INPUT DATA
*
* PLACEHOLDER: Insert actual data tables here.
* See header comments for data sources and units.
*===========================================================================

*---------------------------------------------------------------------------
* PLACEHOLDER: Alldata(i,*)
* Regional production, trade, consumption, and prices
* Sources: ITC Trade Map (HS 440131), FAO, USDA FAS
* Units: metric tons (volumes), USD per metric ton (prices)
* Columns: Production, Import, Export, Consumption, Price
*---------------------------------------------------------------------------
Parameter Alldata(i,*);
* Insert Table Alldata(i,*) with actual data here

*---------------------------------------------------------------------------
* PLACEHOLDER: Tradeflows(i,j)
* Bilateral trade matrix (metric tons), 14x14
* Source: ITC Trade Map (HS 440131), reconciled with FAO via RAS
* Diagonal elements computed by the model
*---------------------------------------------------------------------------
Parameter Tradeflows(i,j);
* Insert Table Tradeflows(i,j) with actual data here

*---------------------------------------------------------------------------
* PLACEHOLDER: GDPdata(i,year)
* GDP in billions USD PPP, 2020-2030
* Source: IMF World Economic Outlook, World Bank WDI
*---------------------------------------------------------------------------
Parameter GDPdata(i,year);
* Insert Table GDPdata(i,year) with actual data here

*---------------------------------------------------------------------------
* PLACEHOLDER: POPdata(i,year)
* Population in millions, 2020-2030
* Source: UN World Population Prospects, US Census Bureau
*---------------------------------------------------------------------------
Parameter POPdata(i,year);
* Insert Table POPdata(i,year) with actual data here

*---------------------------------------------------------------------------
* PLACEHOLDER: SH(i,j)
* Shipping costs (USD per metric ton), 14x14
* Source: Argus Biomass Markets, bulk shipping indices
* Diagonal: 15 USD/ton (internal transport cost)
*---------------------------------------------------------------------------
Parameter SH(i,j);
* Insert Table SH(i,j) with actual data here

*---------------------------------------------------------------------------
* PLACEHOLDER: taxduty(i,j)
* Tariff rates (USD per metric ton ad valorem equivalent), 14x14
* Source: WTO Tariff Profiles, national customs authorities
*---------------------------------------------------------------------------
Parameter taxduty(i,j);
* Insert Table taxduty(i,j) with actual data here


*===========================================================================
* QUALITY AND PRICE ADJUSTMENT FACTORS
*===========================================================================
Parameter quality_factor(i) 'Pellet quality index by region' /
    CHN 0.95, US_NE 1.05, US_NC 1.05, US_SE 1.10, US_SC 1.10,
    US_RM 1.02, US_PC 1.02, GBR 1.08, CAN 1.10, RUS 0.98,
    JPN 1.05, VNM 0.92, EU 1.12, ROW 1.00 /;

Parameter base_price_adj(i) 'Price reporting adjustment factor' /
    CHN 0.95, US_NE 1.08, US_NC 1.08, US_SE 1.12, US_SC 1.12,
    US_RM 1.05, US_PC 1.05, GBR 1.15, CAN 1.10, RUS 0.92,
    JPN 1.15, VNM 0.90, EU 1.20, ROW 1.00 /;

*===========================================================================
* CORE MODEL PARAMETERS
*===========================================================================
Scalar
    error    'Small positive number for numerical stability' / 1e-6 /
    sigma    'Quadratic penalty for new trade routes (Eq. 9)' / 0.0001 /
    eps1     'Substitution elasticity in transport cost function (Eq. 7)' / 2 /
    total_years 'Number of years in simulation' / 11 /;

Parameters
    trade01(i,j), tc1(i,j), tariff(i,j), producer_price(i),
    demand_elas(i), supply_elas(i), original_supply(i), original_demand(i),
    existing_trade_binary(i,j), existing_trade(i,j), adv(i,j),
    GDP_pc(i,year), income_elasticity(i), tech_progress_rate(i);

original_supply(i) = Alldata(i,'Production');
original_demand(i) = Alldata(i,'Consumption');
producer_price(i) = Alldata(i,'Price') * base_price_adj(i);

tc1(i,j) = SH(i,j) * quality_factor(i) * quality_factor(j) / 2;
tc1(i,j)$(sameas(i,j)) = 15;                                    # Internal transport
tc1(i,j)$(tc1(i,j) = 0 and not sameas(i,j)) = 15;              # Default for missing
tariff(i,j) = taxduty(i,j) * quality_factor(i);

*---------------------------------------------------------------------------
* Elasticity parameterization
* Demand: Kristoefel et al. (2016), Supply: Kristoefel et al. (2016)
* Income: GFTM (Jonsson et al. 2015), Tech: 2pct learning-by-doing
*---------------------------------------------------------------------------
demand_elas(i) = 0.70;
demand_elas('EU') = 0.65;  demand_elas('GBR') = 0.68;
demand_elas('VNM') = 0.80; demand_elas('CHN') = 0.75;
demand_elas('RUS') = 0.75; demand_elas('ROW') = 0.80;

supply_elas(i) = 1.10;
supply_elas('US_SE') = 1.15; supply_elas('US_SC') = 1.12;
supply_elas('VNM') = 1.15;  supply_elas('CHN') = 1.12;
supply_elas('RUS') = 1.12;  supply_elas('ROW') = 1.15;

income_elasticity(i) = 0.25;    # Eq. 4
tech_progress_rate(i) = 0.02;   # Eq. 6
GDP_pc(i,year) = GDPdata(i,year) / (POPdata(i,year) + 1e-6);

trade01(i,j) = Tradeflows(i,j);
loop(i,
    trade01(i,i) = original_supply(i) - sum(j$(not sameas(i,j)), trade01(i,j));
    trade01(i,i) = max(error, trade01(i,i));
);
adv(i,j) = tariff(i,j) / (producer_price(i) + tc1(i,j) + 1e-6);

*---------------------------------------------------------------------------
* ROW residual adjustment to ensure global balance
*---------------------------------------------------------------------------
Parameters supply_diff(i), demand_diff(i);
supply_diff(i) = sum(j, trade01(i,j)) - original_supply(i);
demand_diff(i) = sum(j, trade01(j,i)) - original_demand(i);

loop(i$(not sameas(i,'ROW')),
    if(supply_diff(i) > 0,
        trade01(i,'ROW') = max(0, trade01(i,'ROW') - supply_diff(i));
    else
        if(supply_diff(i) < 0,
            trade01(i,'ROW') = trade01(i,'ROW') + abs(supply_diff(i));
        );
    );
    if(demand_diff(i) > 0,
        trade01('ROW',i) = max(0, trade01('ROW',i) - demand_diff(i));
    else
        if(demand_diff(i) < 0,
            trade01('ROW',i) = trade01('ROW',i) + abs(demand_diff(i));
        );
    );
);
loop(i,
    trade01(i,i) = original_supply(i) - sum(j$(not sameas(i,j)), trade01(i,j));
    trade01(i,i) = max(error, trade01(i,i));
);

Scalar minimum_trade_threshold / 1e-3 /;
existing_trade_binary(i,j) = 0;
existing_trade_binary(i,j)$(trade01(i,j) > minimum_trade_threshold) = 1;
existing_trade_binary(i,i) = 1;
existing_trade_binary(i,'ROW') = 1;
existing_trade_binary('ROW',i) = 1;
existing_trade(i,j)$existing_trade_binary(i,j) = max(error, 0.5 * trade01(i,j)); # T_tilde (Eq. 7)

Parameters supply03(i), demand03(i), conprice02(i);
supply03(i) = sum(j, trade01(i,j));
demand03(i) = sum(j, trade01(j,i));
conprice02(i) = producer_price(i) + tc1(i,i);
conprice02(i)$sum(j, existing_trade_binary(j,i)) =
    smin(j$(existing_trade_binary(j,i)), producer_price(j) + tc1(j,i) + tariff(j,i));

*===========================================================================
* STAGE 1: INITIAL SPATIAL EQUILIBRIUM (NLP)
*===========================================================================
Variables trade1(i,j), obj1;
Positive Variable trade1;

Parameter trade_preservation_weight(i,j);
trade_preservation_weight(i,j)$existing_trade_binary(i,j) =
    0.9 + 0.2 * log(1 + trade01(i,j) / (1 + error));

trade1.l(i,j) = trade01(i,j) + error;
trade1.fx(i,j)$(trade01(i,j) > 0 and not sameas(i,j)
    and not sameas(i,'ROW') and not sameas(j,'ROW')) = trade01(i,j);
trade1.fx(i,j)$(trade01(i,j) = 0 and not sameas(i,j)
    and not sameas(i,'ROW') and not sameas(j,'ROW')) = 0;
trade1.fx('US_SE','GBR') = trade01('US_SE','GBR');
trade1.fx('US_SC','GBR') = trade01('US_SC','GBR');
trade1.fx(i,i) = trade01(i,i);

Equations eq_obj1, eq_balance1(i);

eq_obj1..
    obj1 =e=
    sum((i,j)$(existing_trade_binary(i,j)),
        tariff(i,j) * trade1(i,j)
      + eps1/(1+eps1) * tc1(i,j)
        * (trade1(i,j) / max(error, trade01(i,j)))**((1+eps1)/eps1)
        * trade1(i,j)
      + 0.5 * trade_preservation_weight(i,j) * sqr(trade1(i,j) - trade01(i,j))
    )
    + sum((i,j)$(not existing_trade_binary(i,j)),
        (0.05*producer_price(i) + tariff(i,j) + tc1(i,j)) * trade1(i,j)
      + 0.5 * sigma * sqr(trade1(i,j))
    );

eq_balance1(i)..
    sum(j, trade1(j,i) - trade1(i,j)) =e= demand03(i) - supply03(i);

Model stage1 / eq_obj1, eq_balance1 /;
stage1.scaleopt = 1; stage1.workspace = 200;
Solve stage1 using NLP minimizing obj1;

*===========================================================================
* STAGE 2: ITERATIVE CALIBRATION (NLP with penalty method)
*===========================================================================
Parameters
    current_tc1(i,j), current_tariff(i,j), current_adv(i,j),
    current_prodprice(i), current_trade01(i,j), current_trade1(i,j),
    current_conprice02(i), current_supply03(i), current_demand03(i),
    current_existing_binary(i,j), current_existing_trade(i,j),
    current_calib(i,j), current_pi0(i,j), current_trade_pres_weight(i,j);

Scalar avg_tc, avg_p, avg_trd, current_mu, count, pen_prev,
       current_pen_startingpoint, current_z_startingpoint,
       current_pen0, current_z0, current_zz0, scaling_weight, final_update;

Variables tc2(i,j), prodprice2(i), conprice2(i), trade2(i,j), pi(i,j),
          z, zz, pen, tariff2(i,j);
Positive Variables tc2, prodprice2, conprice2, trade2, pi, pen, tariff2;
Equations eq_obj2, eq_PRLINK1(i,j), eq_pen, eq_zz, eq_tariff2(i,j), eq_flow_balance(i);

Scalar mu / 0.01 /, d_mu / 0.005 /, max_iter / 60 /, tol / 1 /;
Scalar wtc / 1 /, wp / 20 /, wx / 15 /;

current_tc1(i,j) = tc1(i,j); current_tariff(i,j) = tariff(i,j);
current_adv(i,j) = adv(i,j); current_prodprice(i) = producer_price(i);
current_trade01(i,j) = trade01(i,j); current_trade1(i,j) = trade1.l(i,j);
current_conprice02(i) = conprice02(i); current_supply03(i) = supply03(i);
current_demand03(i) = demand03(i); current_existing_binary(i,j) = existing_trade_binary(i,j);
current_existing_trade(i,j) = existing_trade(i,j); current_calib(i,j) = 0;
current_trade_pres_weight(i,j) = trade_preservation_weight(i,j);

avg_tc = max(1, sum((i,j)$(current_tc1(i,j)>0), current_tc1(i,j)) / max(1e-6, sum((i,j)$(current_tc1(i,j)>0), 1)));
avg_p = max(1, sum(i$(current_prodprice(i)>0), current_prodprice(i)) / max(1e-6, sum(i$(current_prodprice(i)>0), 1)));
avg_trd = max(1, sum((i,j)$(current_trade01(i,j)>0), current_trade01(i,j)) / max(1e-6, sum((i,j)$(current_trade01(i,j)>0), 1)));

current_pi0(i,j) = 0;
current_pi0(i,j)$current_existing_binary(i,j) =
    abs(current_tc1(i,j) * (current_trade1(i,j)/current_existing_trade(i,j))**(1/eps1)
        + current_tariff(i,j) + current_prodprice(i) - current_conprice02(j));
current_pi0(i,j)$(not current_existing_binary(i,j)) =
    abs(1.2*current_prodprice(i) + current_tc1(i,j) + current_tariff(i,j)
        + sigma*current_trade1(i,j) - current_conprice02(j));

current_pen_startingpoint = mu * sum((i,j), current_pi0(i,j) * current_trade1(i,j));
current_z_startingpoint = wx * sum((i,j), sqr(current_trade1(i,j) - current_trade01(i,j)));
scaling_weight = 0.01 * current_pen_startingpoint / (current_z_startingpoint + 1e-6);
current_pen0 = current_pen_startingpoint; current_z0 = current_z_startingpoint;
current_zz0 = current_z0 + current_pen0;

tc2.lo(i,j) = 0; tc2.lo(i,j)$(sameas(i,j)) = current_tc1(i,j); tc2.l(i,j) = current_tc1(i,j);
prodprice2.lo(i) = 0; prodprice2.l(i) = current_prodprice(i);
conprice2.lo(i) = 0; conprice2.l(i) = current_conprice02(i);
trade2.lo(i,j) = error; trade2.l(i,j) = current_trade1(i,j);
pi.lo(i,j) = 0; pi.l(i,j) = current_pi0(i,j);
z.lo = 0; z.l = current_z0; zz.lo = 0; zz.l = current_zz0;
pen.lo = 0; pen.l = current_pen0;
tariff2.lo(i,j) = 0; tariff2.l(i,j) = current_tariff(i,j);
trade2.fx('US_SE','GBR') = trade01('US_SE','GBR');
trade2.fx('US_SC','GBR') = trade01('US_SC','GBR');

eq_obj2..
    z =e= wtc * sum((i,j), sqr((tc2(i,j) - current_tc1(i,j)) / avg_tc))
       + wp * sum(i, sqr((prodprice2(i) - current_prodprice(i)) / avg_p))
       + wx * sum((i,j), sqr((trade2(i,j) - current_trade01(i,j)) / avg_trd)
                         * current_trade_pres_weight(i,j));

eq_PRLINK1(i,j)..
    (prodprice2(i) + tariff2(i,j) + current_calib(i,j)
     + (tc2(i,j) - current_calib(i,j))
       * (trade2(i,j) / (current_existing_trade(i,j) + 0.0001))**(1/eps1)
    )$current_existing_binary(i,j)
    + (1.2*prodprice2(i) + current_calib(i,j) + (tc2(i,j) - current_calib(i,j))
       + tariff2(i,j) + sigma*trade2(i,j)
    )$(not current_existing_binary(i,j))
    =e= conprice2(j) + pi(i,j);

eq_pen.. pen =e= mu * sum((i,j), pi(i,j) * trade2(i,j));
eq_zz.. zz =e= z + pen;
eq_tariff2(i,j).. tariff2(i,j) =e= current_adv(i,j) * (prodprice2(i) + tc2(i,j) - current_calib(i,j));
eq_flow_balance(i).. sum(j, trade2(j,i) - trade2(i,j)) =e= current_demand03(i) - current_supply03(i);

Model stage2 / eq_obj2, eq_PRLINK1, eq_pen, eq_zz, eq_tariff2, eq_flow_balance /;

Set iter / 1*60 /;
Parameters tc_diff(i,j), dummy(i,j), calib_update(i,j);
Parameters sol_trade2(i,j), sol_tc2(i,j), sol_prodprice2(i), sol_conprice2(i), sol_calib_final(i,j);

count = 0; pen_prev = +INF; final_update = 0; current_mu = mu;

loop(iter$(count < max_iter),
    Solve stage2 using NLP minimizing zz;
    tc_diff(i,j) = tc2.l(i,j) - current_tc1(i,j);
    dummy(i,j) = 1$(tc_diff(i,j) > 0);
    calib_update(i,j) = dummy(i,j) * tc_diff(i,j);
    current_calib(i,j) = current_calib(i,j) + max(0, calib_update(i,j));
    if(pen.l / current_mu <= tol, break;);
    current_mu = current_mu + d_mu; count = count + 1;
);

sol_trade2(i,j) = trade2.l(i,j); sol_tc2(i,j) = tc2.l(i,j);
sol_prodprice2(i) = prodprice2.l(i); sol_conprice2(i) = conprice2.l(i);
sol_calib_final(i,j) = current_calib(i,j);


*===========================================================================
* STAGE 3: DYNAMIC MCP SIMULATION
*
* Equations correspond to manuscript Equations 1-11:
*   eq_PROD      -> Eq. 1   eq_DEM       -> Eq. 2
*   eq_DPRICEDIF -> Eq. 3   eq_SPRICEDIF -> Eq. 5
*   eq_PRLINK2   -> Eq. 7,9 eq_tariff3   -> Eq. 10
*   eq_PRLINK_EUDR -> Eq. 7+11
*===========================================================================
Parameters
    A_dem(i), B_dem(i), C_sup(i), D_sup(i),
    A_dem_Base(i,sim), B_dem_Base(i,sim), C_sup_Base(i,sim), D_sup_Base(i,sim),
    supply_shock(i), price_increment(i), sup_cost_tc(i,j),
    demand_elas_mc(i,sim), supply_elas_mc(i,sim),
    calibrated_trade_flows(i,j), demand_shock_factor(i,year,scenario),
    eudr_admin_cost(i,j), eudr_risk_premium(i,j), eudr_supply_disruption(i),
    eudr_compliance_cost(i), eudr_certification_cost(i), eudr_traceability_cost(i),
    tc_increase_factor(year), tc_increase_factor_dyn(year), tc2_init(i,j);

Scalars
    short_term_demand_elas_scaling / 1.0 /
    short_term_supply_elas_scaling / 0.9 /
    error_scale / 10 /
    max_increase / 0.10 /
    min_increase / 0.05 /
    eudr_certification_cost_base / 10 /
    eudr_traceability_cost_base  / 6 /
    eudr_supply_withdrawal       / 0.02 /
    eudr_base_compliance_rate    / 0.0017 /
    eudr_large_compliance_rate   / 0.0006 /;

calibrated_trade_flows(i,j) = sol_trade2(i,j);
tc2_init(i,j) = sol_tc2(i,j);
A_dem(i) = 0; B_dem(i) = 0; C_sup(i) = 0; D_sup(i) = 0;
A_dem_Base(i,sim) = 0; B_dem_Base(i,sim) = 0;
C_sup_Base(i,sim) = 0; D_sup_Base(i,sim) = 0;
supply_shock(i) = 0; price_increment(i) = 0;
sup_cost_tc(i,j) = 0; demand_elas_mc(i,sim) = 0; supply_elas_mc(i,sim) = 0;

*---------------------------------------------------------------------------
* EUDR cost initialization (Section 3.4 and EC SWD(2021) 326)
*---------------------------------------------------------------------------
eudr_compliance_cost(i) = eudr_large_compliance_rate;
eudr_compliance_cost(i)$(not EU_set(i)) = eudr_base_compliance_rate;
eudr_compliance_cost('VNM') = eudr_base_compliance_rate * 1.5;
eudr_compliance_cost('ROW') = eudr_base_compliance_rate * 1.3;
eudr_compliance_cost('RUS') = eudr_base_compliance_rate * 1.4;

eudr_certification_cost(i) = eudr_certification_cost_base;
eudr_certification_cost('VNM') = eudr_certification_cost_base * 1.2;
eudr_certification_cost('ROW') = eudr_certification_cost_base * 1.15;
eudr_traceability_cost(i) = eudr_traceability_cost_base;
eudr_traceability_cost('VNM') = eudr_traceability_cost_base * 1.3;
eudr_traceability_cost('ROW') = eudr_traceability_cost_base * 1.2;

eudr_admin_cost(i,j) = 0;
eudr_admin_cost(i,'EU')$(not EU_set(i)) = eudr_certification_cost(i) + eudr_traceability_cost(i);
eudr_admin_cost(i,'GBR')$(not EU_set(i)) = eudr_certification_cost(i) + eudr_traceability_cost(i);

eudr_supply_disruption(i) = 0;
eudr_supply_disruption(i)$(not EU_set(i)) = eudr_supply_withdrawal;
eudr_supply_disruption('US_SE') = 0.015;   # Dispersed ownership
eudr_supply_disruption('US_SC') = 0.015;
eudr_supply_disruption('CAN')   = 0.012;   # Consolidated ownership
eudr_supply_disruption('VNM')   = 0.035;   # Developing country
eudr_supply_disruption('ROW')   = 0.030;
eudr_supply_disruption('RUS')   = 0.025;

eudr_risk_premium(i,j) = 0;
eudr_risk_premium(i,'EU')$(not EU_set(i)) = 2;
eudr_risk_premium(i,'GBR')$(not EU_set(i)) = 2;
eudr_risk_premium('VNM','EU') = 4;
eudr_risk_premium('ROW','EU') = 3.5;
eudr_risk_premium('RUS','EU') = 3;

tc_increase_factor(year) = 1;                                   # Eq. 11: static
tc_increase_factor(year)$(ord(year) ge 7) = 1 + min_increase;
tc_increase_factor_dyn(year) = 1;                                # Eq. 11: dynamic
tc_increase_factor_dyn(year)$(ord(year) ge 7) = 1 + min_increase +
    (max_increase - min_increase) * ((ord(year) - 6) / (total_years - 6))**1.2;
demand_shock_factor(i,year,scenario) = 1;

*---------------------------------------------------------------------------
* MCP Variables and Equations
*---------------------------------------------------------------------------
Positive Variables
    prodprice3(i), conprice3(i), demand(i), supply(i), trade3(i,j), tariff3(i,j);

Equations
    eq_PROD(i), eq_DEM(i), eq_DPRICEDIF(i), eq_SPRICEDIF(i),
    eq_PRLINK2(i,j), eq_PRLINK_EUDR(i,j), eq_tariff3(i,j);

eq_PROD(i).. supply(i) =g= sum(j, trade3(i,j));                # Eq. 1
eq_DEM(i).. sum(j, trade3(j,i)) =g= demand(i);                 # Eq. 2
eq_DPRICEDIF(i).. conprice3(i) =g= A_dem(i) - B_dem(i) * demand(i);  # Eq. 3
eq_SPRICEDIF(i).. C_sup(i) + (supply_shock(i)*D_sup(i)) + D_sup(i)*supply(i) =g= prodprice3(i);  # Eq. 5

eq_PRLINK2(i,j)..                                               # Eq. 7 and 9
    (prodprice3(i) + price_increment(i) + sol_calib_final(i,j) + sup_cost_tc(i,j) + tariff3(i,j)
     + (tc2.l(i,j) - sol_calib_final(i,j))
       * (trade3(i,j) / (current_existing_trade(i,j) + 0.0001))**(1/eps1)
    )$current_existing_binary(i,j)
    + (1.2*prodprice3(i) + price_increment(i) + sol_calib_final(i,j)
       + (tc2.l(i,j) - sol_calib_final(i,j))
       + tariff3(i,j) + sigma * trade3(i,j)
    )$(not current_existing_binary(i,j))
    =g= conprice3(j);

eq_PRLINK_EUDR(i,j)..                                           # Eq. 7 + 11
    (prodprice3(i) + price_increment(i) + sol_calib_final(i,j) + sup_cost_tc(i,j) + tariff3(i,j)
     + eudr_admin_cost(i,j) + eudr_risk_premium(i,j)
     + (tc2.l(i,j) - sol_calib_final(i,j))
       * (trade3(i,j) / (current_existing_trade(i,j) + 0.0001))**(1/eps1)
    )$current_existing_binary(i,j)
    + (1.2*prodprice3(i) + price_increment(i) + sol_calib_final(i,j)
       + (tc2.l(i,j) - sol_calib_final(i,j))
       + eudr_admin_cost(i,j) + eudr_risk_premium(i,j)
       + tariff3(i,j) + sigma * trade3(i,j)
    )$(not current_existing_binary(i,j))
    =g= conprice3(j);

eq_tariff3(i,j).. tariff3(i,j) =e= adv(i,j)                    # Eq. 10
    * (prodprice3(i) + price_increment(i) + sol_tc2(i,j) - sol_calib_final(i,j));

Model stage3 / eq_PROD.prodprice3, eq_DEM.conprice3, eq_DPRICEDIF.demand,
               eq_SPRICEDIF.supply, eq_PRLINK2.trade3, eq_tariff3.tariff3 /;
Model stage3_EUDR / eq_PROD.prodprice3, eq_DEM.conprice3, eq_DPRICEDIF.demand,
                    eq_SPRICEDIF.supply, eq_PRLINK_EUDR.trade3, eq_tariff3.tariff3 /;

*---------------------------------------------------------------------------
* Result storage (initialized to zero to prevent Error 141)
*---------------------------------------------------------------------------
Parameters
    prodprice_scenario(i,year,sim,scenario), conprice_scenario(i,year,sim,scenario),
    demand_scenario(i,year,sim,scenario), supply_scenario(i,year,sim,scenario),
    trade_scenario(i,j,year,sim,scenario),
    import_scenario(i,year,sim,scenario), export_scenario(i,year,sim,scenario);

prodprice_scenario(i,year,sim,scenario) = 0; conprice_scenario(i,year,sim,scenario) = 0;
demand_scenario(i,year,sim,scenario) = 0; supply_scenario(i,year,sim,scenario) = 0;
trade_scenario(i,j,year,sim,scenario) = 0;
import_scenario(i,year,sim,scenario) = 0; export_scenario(i,year,sim,scenario) = 0;

*===========================================================================
* MONTE CARLO SIMULATION LOOP (Section 3.3)
*===========================================================================
Parameters supply3_init(i), demand3_init(i), stocks(i), stocks_min(i);

loop(sim,
    loop(i,
        demand_elas_mc(i,sim) = demand_elas(i) * uniform(0.85, 1.15);
        supply_elas_mc(i,sim) = supply_elas(i) * uniform(0.85, 1.15);
    );
    demand_elas_mc('EU',sim) = 0.65 * uniform(0.85, 1.15);
    demand_elas_mc('GBR',sim) = 0.68 * uniform(0.85, 1.15);
    supply_elas_mc('US_SE',sim) = 1.15 * uniform(0.85, 1.15);
    supply_elas_mc('US_SC',sim) = 1.12 * uniform(0.85, 1.15);
);

loop(sim,
    loop(i,  # Calibrate demand/supply functions for this MC draw
        B_dem_Base(i,sim) = conprice2.l(i) / (sum(j, trade2.l(j,i))
            * demand_elas_mc(i,sim) * short_term_demand_elas_scaling + 1e-6);
        A_dem_Base(i,sim) = conprice2.l(i) + B_dem_Base(i,sim) * sum(j, trade2.l(j,i));
        D_sup_Base(i,sim)$(sum(j, trade2.l(i,j)) > 1) = prodprice2.l(i)
            / (sum(j, trade2.l(i,j)) * supply_elas_mc(i,sim) * short_term_supply_elas_scaling + 1e-6);
        D_sup_Base(i,sim)$(sum(j, trade2.l(i,j)) <= 1) =
            sum(j$D_sup_Base(j,sim), D_sup_Base(j,sim)) / (sum(j$D_sup_Base(j,sim), 1) + 1e-6);
        C_sup_Base(i,sim) = prodprice2.l(i) - D_sup_Base(i,sim) * sum(j, trade2.l(i,j));
    );

    loop(scenario,
        sup_cost_tc(i,j) = 0; supply_shock(i) = 0; price_increment(i) = 0;
        supply3_init(i) = sum(j, trade2.l(i,j));
        demand3_init(i) = sum(j, trade2.l(j,i));
        stocks(i) = 0.08 * supply3_init(i);
        stocks_min(i) = 0.04 * supply3_init(i);
        tc2.l(i,j) = tc2_init(i,j);
        demand_shock_factor(i,year,scenario) = 1;

        loop(year,
            A_dem(i) = A_dem_Base(i,sim)                         # Eq. 4: income-driven shift
                * (GDP_pc(i,year) / GDP_pc(i,'2020'))**income_elasticity(i)
                * demand_shock_factor(i,year,scenario);
            B_dem(i) = B_dem_Base(i,sim);
            C_sup(i) = C_sup_Base(i,sim) * (1 - tech_progress_rate(i))**(ord(year)-1);  # Eq. 6
            D_sup(i) = D_sup_Base(i,sim);

            if(ord(year) eq 1,                                   # Initialize from base
                prodprice3.l(i) = prodprice2.l(i); conprice3.l(i) = conprice2.l(i);
                demand.l(i) = sum(j, trade2.l(j,i)); supply.l(i) = sum(j, trade2.l(i,j));
                trade3.l(i,j) = trade2.l(i,j);
            else                                                 # Initialize from previous year
                prodprice3.l(i) = prodprice_scenario(i,year-1,sim,scenario);
                conprice3.l(i) = conprice_scenario(i,year-1,sim,scenario);
                demand.l(i) = demand_scenario(i,year-1,sim,scenario);
                supply.l(i) = supply_scenario(i,year-1,sim,scenario);
                trade3.l(i,j) = trade_scenario(i,j,year-1,sim,scenario);
            );

            prodprice3.lo(i) = 0; conprice3.lo(i) = 0;          # Variable bounds
            trade3.lo(i,j) = error / error_scale;
            supply.lo(i) = card(i) * (error / error_scale);
            supply.up(i) = supply.l(i) + (stocks(i) - stocks_min(i));
            demand.lo(i) = card(i) * (error / error_scale);

            if((sameas(scenario,'EUDR_Base') or sameas(scenario,'EUDR_Plus') or  # Wider bounds for EUDR
                sameas(scenario,'EUDR_Base_Dyn') or sameas(scenario,'EUDR_Plus_Dyn')),
                loop((i,j)$(calibrated_trade_flows(i,j) > error),
                    trade3.lo(i,j) = max(trade3.lo(i,j), 0.7 * calibrated_trade_flows(i,j));
                    trade3.up(i,j) = 1.3 * calibrated_trade_flows(i,j);
                );
            else
                loop((i,j)$(calibrated_trade_flows(i,j) > error),
                    trade3.lo(i,j) = max(trade3.lo(i,j), 0.85 * calibrated_trade_flows(i,j));
                    trade3.up(i,j) = 1.15 * calibrated_trade_flows(i,j);
                );
            );

            if(not sameas(scenario,'Base'),                      # EUDR shocks from year 7 (2026)
                if((sameas(scenario,'EUDR_Base') or sameas(scenario,'EUDR_Plus') or
                    sameas(scenario,'EUDR_Base_Dyn') or sameas(scenario,'EUDR_Plus_Dyn')),

                    if(ord(year) eq 7,                           # Initial EUDR shock
                        tc2.l(i,'EU')$(not EU_set(i)) = tc2_init(i,'EU') * tc_increase_factor('2026');
                        sup_cost_tc(i,'EU')$(not EU_set(i)) = eudr_admin_cost(i,'EU');
                        supply_shock(i)$(not EU_set(i)) = -supply3_init(i) * eudr_supply_disruption(i) * 0.7;
                        supply.up(i)$(not EU_set(i)) = supply.up(i) * (1 - eudr_supply_disruption(i) * 0.7);
                        price_increment(i)$(not EU_set(i)) = eudr_risk_premium(i,'EU');
                        demand_shock_factor('EU',year,scenario) = 1.02;
                        demand_shock_factor('GBR',year,scenario) = 1.01;

                        if((sameas(scenario,'EUDR_Plus') or sameas(scenario,'EUDR_Plus_Dyn')),  # UK regulated too
                            tc2.l(i,'GBR')$(not EU_set(i)) = tc2_init(i,'GBR') * tc_increase_factor('2026');
                            sup_cost_tc(i,'GBR')$(not EU_set(i)) = eudr_admin_cost(i,'GBR');
                            price_increment(i)$(not EU_set(i)) = price_increment(i) + eudr_risk_premium(i,'GBR') * 0.7;
                        );

                    elseif (ord(year) > 7 and (sameas(scenario,'EUDR_Base_Dyn') or sameas(scenario,'EUDR_Plus_Dyn'))),
                        tc2.l(i,'EU')$(not EU_set(i)) = tc2.l(i,'EU')   # Escalating costs post-2026
                            * (tc_increase_factor_dyn(year) / tc_increase_factor_dyn(year-1));
                        supply_shock(i)$(not EU_set(i)) = -supply3_init(i) * eudr_supply_disruption(i)
                            * (0.7 + 0.03*(ord(year)-7) - 0.01*sqr(ord(year)-7));
                        sup_cost_tc(i,'EU')$(not EU_set(i)) = eudr_admin_cost(i,'EU')
                            * (1 + 0.015*(ord(year)-7) - 0.002*sqr(ord(year)-7));
                        demand_shock_factor('EU',year,scenario) = 1.02 + 0.005*(ord(year)-7);

                        if(sameas(scenario,'EUDR_Plus_Dyn'),
                            tc2.l(i,'GBR')$(not EU_set(i)) = tc2.l(i,'GBR')
                                * (tc_increase_factor_dyn(year) / tc_increase_factor_dyn(year-1));
                            sup_cost_tc(i,'GBR')$(not EU_set(i)) = eudr_admin_cost(i,'GBR')
                                * (1 + 0.015*(ord(year)-7) - 0.002*sqr(ord(year)-7));
                            demand_shock_factor('GBR',year,scenario) = 1.01 + 0.003*(ord(year)-7);
                        );
                    );
                );
            );

            if(((sameas(scenario,'EUDR_Base') or sameas(scenario,'EUDR_Plus') or  # Solve
                 sameas(scenario,'EUDR_Base_Dyn') or sameas(scenario,'EUDR_Plus_Dyn'))
                 and ord(year) ge 7),
                Solve stage3_EUDR using MCP;
            else
                Solve stage3 using MCP;
            );

            prodprice_scenario(i,year,sim,scenario) = prodprice3.l(i);    # Store results
            conprice_scenario(i,year,sim,scenario) = conprice3.l(i);
            demand_scenario(i,year,sim,scenario) = demand.l(i);
            supply_scenario(i,year,sim,scenario) = supply.l(i);
            trade_scenario(i,j,year,sim,scenario) = trade3.l(i,j);
            import_scenario(i,year,sim,scenario) = sum(j$(not sameas(i,j)), trade3.l(j,i));
            export_scenario(i,year,sim,scenario) = sum(j$(not sameas(i,j)), trade3.l(i,j));
        ); # end year
    ); # end scenario
); # end sim