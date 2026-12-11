3-Station Metro Public Information System (PIS) — Verilog RTL
​A modular, real-time, noise-immune Verilog RTL implementation of a 3-station metro Public Information System (PIS) featuring an AXI4-Lite control interface, a custom 32-bit inter-station framing protocol with XOR checksums, input synchronization/debouncing, watchdog fail-safe recovery, and automated train delay detection and reporting.
​Key Features
​Modular 3-Station Architecture: Independent station controllers (station1_node, station2_node, station3_node) coordinated over a deterministic inter-station link.
​Noise-Immune 32-Bit Link Protocol: Custom frame encoding/decoding (station_link_codec) protected by XOR checksum verification to reject corrupted packets.
​Hardware Conditioning & Fail-Safe Logic: Multi-stage input synchronizers, debounce filtering (sync_debounce), and watchdog timers for fault-tolerant operation.
​AXI4-Lite Control & Status Interface: Memory-mapped register bank (axi4_lite_pis_regs) supporting manual announcement triggers, system status monitoring, and configurable train delay timers.
​Multi-Modal Passenger & Operator Outputs: Synchronized passenger LED messaging (passenger_led_display), audio announcements (passenger_speaker), and operator console diagnostics (operator_display).
​Self-Checking Verification Suite: Automated testbenches verifying normal transit flows, AXI4-Lite register transactions, manual overrides, and train delay fault scenarios.
​Repository Structure
pis_sim/
├── axi4_lite_pis_regs.v      # AXI4-Lite slave register interface & delay timer control
├── station1_node.v           # Station 1 FSM, arrival/platform & delay handling
├── station2_node.v           # Station 2 FSM, arrival/platform & delay handling
├── station3_node.v           # Station 3 FSM, arrival/platform & delay handling
├── station_link_codec.v      # 32-bit inter-station frame encoder/decoder with XOR checksum
├── sync_debounce.v           # Input synchronizer & digital debounce filter
├── operator_display.v        # Operator console status & delay alert controller
├── passenger_led_display.v   # Platform LED display message driver
├── passenger_speaker.v       # Platform audio announcement trigger logic
├── tb_pis_full_axi.v         # Full-system self-checking testbench (AXI4-Lite + Delay scenarios)
├── tb_pis_core.v             # Core PIS logic verification testbench
└── tb_metro_3stations.v      # Multi-station end-to-end transit testbench
Quick Simulation (Icarus Verilog)
​To compile and run the full self-checking AXI4-Lite & delay testbench locally or in GitHub Codespaces:
cd pis_sim
iverilog -o sim_full.out \
  axi4_lite_pis_regs.v \
  station1_node.v \
  station2_node.v \
  station3_node.v \
  station_link_codec.v \
  sync_debounce.v \
  operator_display.v \
  passenger_led_display.v \
  passenger_speaker.v \
  tb_pis_full_axi.v
vvp sim_full.out
(Simulation binaries .out and waveform dumps .vcd are excluded via .gitignore.)
​Author & More Projects
​Mahyar Heydary — Embedded Systems, Edge AI & Digital RTL Design
​GitHub Portfolio: github.com/mmahyarheydary
