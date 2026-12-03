# 50 MHz target clock (20 ns period); the Timing Analyzer reports the real Fmax
create_clock -name clk -period 20.000 [get_ports {clk}]
derive_clock_uncertainty
