
# FPGA Sensor Diagnostics & Real-Time Monitoring System

![Verilog](https://img.shields.io/badge/Verilog-RTL_Design-543DE0?style=flat-square)
![FPGA](https://img.shields.io/badge/FPGA-Artix--7-blue?style=flat-square)
![Python](https://img.shields.io/badge/Python-3776AB?style=flat-square&logo=python&logoColor=white)
![Vivado](https://img.shields.io/badge/AMD_Vivado-2022.2-E01F27?style=flat-square)
![Visual Studio](https://img.shields.io/badge/Visual_Studio-5C2D91?style=flat-square)
![Status](https://img.shields.io/badge/Status-Implemented-success?style=flat-square)

[![Online Demo](https://img.shields.io/badge/Online_Demo-Launch_Dashboard-238636?style=for-the-badge)](https://davidhernandesz14.github.io/FPGA-Sensor-Diagnostics/web-demo/web-demo.html)

## Project Overview

An independent hardware-software engineering project implementing an FPGA-based sensor acquisition, digital signal processing, diagnostics, and real-time telemetry monitoring system.

Developed using the Nexys A7-100T FPGA development board, the system acquires acceleration and temperature measurements through SPI and I2C communication interfaces. Sensor measurements are processed using custom Verilog modules, buffered, formatted into CRC-protected binary packets, and transmitted to a Python desktop application through UART communication.

The desktop dashboard provides real-time visualization, motion diagnostics, communication health monitoring, and CSV data logging.

An interactive browser-based dashboard is also available, allowing users to explore previously recorded sensor measurements without requiring physical FPGA hardware.

## Project Objectives

- Develop a modular FPGA-based sensor acquisition system.
- Implement SPI, I2C, and UART communication interfaces.
- Perform real-time digital signal processing using Verilog.
- Detect motion and vibration through acceleration measurements.
- Implement FIFO buffering and binary telemetry packet generation.
- Ensure communication integrity through CRC-16 error detection.
- Develop a desktop application for real-time sensor visualization.
- Provide an accessible browser-based demonstration using recorded hardware data.

## System Architecture

The system integrates digital hardware design, embedded communication protocols, signal processing, and software development into a complete monitoring platform.

![System Architecture](docs/FPGA_Sensor_Diagnostics_System_Architecture.png)

### Data Flow

1. The ADXL362 accelerometer acquires three-axis acceleration measurements.
2. The ADT7420 temperature sensor acquires temperature measurements.
3. FPGA communication controllers retrieve sensor data through SPI and I2C.
4. Moving-average filters process the acceleration measurements.
5. Motion detection logic generates diagnostic status flags.
6. Sensor measurements and diagnostic information are stored in a FIFO buffer.
7. The packet formatter generates CRC-protected telemetry packets.
8. The UART transmitter transfers packets to the host computer.
9. The Python dashboard validates, decodes, displays, and records incoming measurements.

## Hardware Specifications

| Component | Specification |
|---|---|
| Development Board | Digilent Nexys A7-100T |
| FPGA Architecture | AMD Artix-7 |
| FPGA Device | XC7A100T-CSG324-1 |
| System Clock | 100 MHz |
| Accelerometer | ADXL362 |
| Temperature Sensor | ADT7420 |
| SPI Frequency | 1 MHz |
| I2C Frequency | 100 kHz |
| UART Baud Rate | 115200 |
| FIFO Data Width | 128 bits |
| FIFO Depth | 16 entries |
| Moving-Average Window | 8 samples |
| Telemetry Packet Size | 20 bytes |
| Error Detection | CRC-16-CCITT |

## FPGA Internal Architecture

The FPGA design follows a modular RTL architecture, separating communication interfaces, signal processing, diagnostic logic, data buffering, and telemetry transmission.

![FPGA Internal Architecture](docs/FPGA_Internal_Architecture.png)

### Verilog Modules

| Module | Function |
|---|---|
| `top_sensor_system.v` | Integrates and coordinates all FPGA modules |
| `spi_master.v` | Implements SPI serial communication |
| `i2c_master.v` | Implements I2C serial communication |
| `adxl362_controller.v` | Controls accelerometer acquisition |
| `adt7420_controller.v` | Controls temperature acquisition |
| `moving_average.v` | Performs moving-average digital filtering |
| `motion_detector.v` | Detects stationary, motion, and vibration conditions |
| `sensor_fifo.v` | Buffers sensor measurements and diagnostic information |
| `packet_formatter.v` | Generates binary telemetry packets and CRC values |
| `uart_tx.v` | Transmits serialized telemetry data |

### Digital Signal Processing

Three moving-average filters process the X, Y, and Z acceleration measurements using an eight-sample window.

The filtering implementation uses running-sum arithmetic and circular buffering to reduce short-term measurement fluctuations while maintaining continuous sensor processing.

### Motion Diagnostics

The motion detection module analyzes acceleration measurements to identify system activity.

Diagnostic conditions include:

- Stationary state
- Motion detected
- Vibration or high activity

The FPGA also supports switch-controlled LED diagnostics for local hardware monitoring.

### FIFO Buffering

A 128-bit, 16-entry FIFO buffer separates sensor acquisition from telemetry transmission.

This allows measurements to be temporarily stored while the UART transmitter processes outgoing packets.

FIFO overflow monitoring provides additional diagnostic information regarding system operation.

## Communication Protocols

### SPI Communication

The SPI interface communicates with the ADXL362 accelerometer at 1 MHz, retrieving three-axis acceleration measurements.

### I2C Communication

The I2C interface communicates with the ADT7420 temperature sensor at 100 kHz.

### UART Communication

Processed sensor information is transmitted to the host computer at 115200 baud through the Nexys A7 USB serial interface.

## Telemetry Packet Structure

Each telemetry packet contains 20 bytes.

| Field | Size | Description |
|---|---:|---|
| Synchronization Header | 2 bytes | Fixed synchronization header |
| Sensor Payload | 16 bytes | Sensor measurements, sequence number, and status flags |
| CRC-16 | 2 bytes | Payload integrity verification |
| Total | 20 bytes | Complete telemetry packet |

The packet formatter calculates a CRC-16-CCITT checksum over the payload using polynomial `0x1021` and an initial value of `0xFFFF`.

The receiving application validates the checksum before accepting sensor measurements.

Packet sequence numbers are used to estimate missing telemetry packets.

## Python Real-Time Monitoring Dashboard

The desktop monitoring application was developed in Python using Microsoft Visual Studio.

The application receives FPGA telemetry through a USB serial connection, synchronizes incoming packets, verifies data integrity, and displays sensor measurements in real time.

![Python Dashboard Architecture](docs/Python_Dashboard_Architecture.png)

### Dashboard Features

- Real-time raw X, Y, and Z acceleration graphs
- Real-time filtered acceleration graphs
- Temperature monitoring in Celsius and Fahrenheit
- Motion and vibration status monitoring
- CRC-16 packet validation
- Packet sequence tracking
- Estimated packet loss monitoring
- Sensor validity indicators
- I2C communication error monitoring
- FIFO overflow monitoring
- Stale-data detection
- Timestamped CSV data logging

### Software Components

| File | Function |
|---|---|
| `FPGA_Sensor_Dashboard.py` | Main monitoring and visualization application |
| `packet_decoder.py` | Telemetry parsing and CRC validation |
| `serial_test.py` | Serial communication testing utility |
| `requirements.txt` | Python package dependencies |

### Python Libraries

- PySerial
- Matplotlib
- Struct
- BinASCII
- CSV
- Collections
- Datetime

## Interactive Online Dashboard

A browser-based demonstration is available through GitHub Pages.

[![Launch Dashboard](https://img.shields.io/badge/Launch-Interactive_Dashboard-238636?style=for-the-badge)](https://davidhernandesz14.github.io/FPGA-Sensor-Diagnostics/web-demo/web-demo.html)

The online dashboard replays previously recorded sensor measurements collected from the physical FPGA system.

### Online Dashboard Features

- Interactive acceleration graphs
- Raw and filtered sensor measurements
- Temperature visualization
- Motion and diagnostic indicators
- Multiple recorded datasets
- Playback and pause controls
- Adjustable playback speed
- Interactive timeline navigation

The online demonstration is implemented using HTML, CSS, and JavaScript.

No backend server, Python installation, or physical FPGA connection is required.

> **Note:** The online dashboard displays recorded hardware telemetry rather than live measurements from a connected FPGA.

## Recorded Sensor Data

The repository includes seven CSV datasets collected during FPGA sensor monitoring sessions.

The datasets contain recorded acceleration measurements, temperature measurements, motion diagnostics, and system status information.

These recordings support offline analysis and provide the data source for the interactive online demonstration.

Recorded datasets are available in the [`data/`](data/) directory.

## Simulation and Verification

Individual RTL modules were developed alongside simulation testbenches to support functional verification.

The repository includes testbenches for:

- SPI communication
- I2C communication
- Accelerometer acquisition
- Temperature acquisition
- Moving-average filtering
- Motion detection
- FIFO buffering
- Telemetry packet formatting
- UART transmission

Simulation files are available in the [`testbench/`](testbench/) directory.

## FPGA Implementation Results

The design was synthesized and implemented using AMD Vivado 2022.2.

### Resource Utilization

| FPGA Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Slice LUTs | 849 | 63,400 | 1.34% |
| Slice Registers | 1,049 | 126,800 | 0.83% |

### Timing Analysis

| Timing Metric | Result |
|---|---:|
| Target Clock Frequency | 100 MHz |
| Worst Negative Slack (WNS) | -0.228 ns |
| Total Negative Slack (TNS) | -1.820 ns |
| Failing Setup Endpoints | 8 |
| Worst Hold Slack (WHS) | +0.067 ns |

The current implementation demonstrates low FPGA resource utilization. However, the routed timing report identifies remaining setup timing violations.

Further RTL optimization and timing analysis are required to achieve complete timing closure at the target clock frequency.

### Implementation Reports

The [`results/`](results/) directory contains Vivado-generated reports covering:

- FPGA resource utilization
- Timing analysis
- Estimated power consumption
- Design rule checks
- Routing status

## Repository Structure

```text
FPGA-Sensor-Diagnostics/
│
├── src/
│   ├── top_sensor_system.v
│   ├── spi_master.v
│   ├── i2c_master.v
│   ├── adxl362_controller.v
│   ├── adt7420_controller.v
│   ├── moving_average.v
│   ├── motion_detector.v
│   ├── sensor_fifo.v
│   ├── packet_formatter.v
│   └── uart_tx.v
│
├── testbench/
│   └── Module simulation testbenches
│
├── constraints/
│   └── Nexys-A7-100-T-Master.xdc
│
├── dashboard/
│   ├── FPGA_Sensor_Dashboard.py
│   ├── packet_decoder.py
│   ├── serial_test.py
│   └── requirements.txt
│
├── data/
│   └── Recorded CSV sensor datasets
│
├── docs/
│   ├── FPGA_Internal_Architecture.png
│   ├── FPGA_Sensor_Diagnostics_System_Architecture.png
│   └── Python_Dashboard_Architecture.png
│
├── results/
│   └── Vivado implementation reports
│
├── web-demo/
│   └── web-demo.html
│
└── README.md
```

## Getting Started

### Hardware Requirements

- Digilent Nexys A7-100T FPGA development board
- USB programming and serial connection
- Computer with AMD Vivado installed

### FPGA Setup

1. Clone or download this repository.
2. Open AMD Vivado.
3. Create a new RTL project.
4. Select the XC7A100T-CSG324-1 FPGA device.
5. Import all Verilog files from the `src/` directory.
6. Import the XDC constraint file from the `constraints/` directory.
7. Set `top_sensor_system` as the top-level module.
8. Import the desired simulation testbenches.
9. Run simulation, synthesis, and implementation.
10. Review implementation and timing results.
11. Generate the bitstream and program the FPGA when the design is ready.

### Desktop Dashboard Setup

Install Python and the required dependencies.

Navigate to the dashboard directory:

```bash
cd dashboard
```

Install the required packages:

```bash
python -m pip install -r requirements.txt
```

Connect the FPGA to the computer through USB.

Identify the assigned serial COM port and update the serial port configuration in `FPGA_Sensor_Dashboard.py`.

The original configuration uses COM4 and a baud rate of 115200.

Run the monitoring application:

```bash
python FPGA_Sensor_Dashboard.py
```

The dashboard will receive and process telemetry packets when the FPGA is programmed and transmitting data.

### Online Demonstration

For users without FPGA hardware, access the browser-based demonstration:

[Launch Online Dashboard](https://davidhernandesz14.github.io/FPGA-Sensor-Diagnostics/web-demo/web-demo.html)

## Technologies Used

### Hardware and Digital Design

- Verilog HDL
- Register Transfer Level (RTL) design
- AMD Artix-7 FPGA
- Digilent Nexys A7-100T
- Finite state machines
- Digital signal processing
- FIFO memory architecture
- SPI, I2C, and UART
- CRC-16 error detection

### Software Development

- Python
- PySerial
- Matplotlib
- HTML
- CSS
- JavaScript
- CSV data processing

### Development Tools

- AMD Vivado 2022.2
- Microsoft Visual Studio
- Vivado Simulator
- Git
- GitHub
- GitHub Pages

## Engineering Skills Demonstrated

- Hardware-software integration
- FPGA architecture and RTL development
- Modular digital system design
- Embedded communication protocols
- Real-time sensor acquisition
- Digital filtering and signal processing
- Memory buffering and data management
- Binary telemetry protocol development
- Communication error detection
- Hardware simulation and verification
- FPGA synthesis and implementation
- Desktop application development
- Interactive web development
- Technical documentation

## Future Improvements

- Achieve complete FPGA timing closure at 100 MHz.
- Implement configurable sensor sampling rates.
- Add automatic serial port detection.
- Expand motion and vibration analysis algorithms.
- Implement frequency-domain vibration analysis.
- Add configurable diagnostic thresholds.
- Introduce additional sensor interfaces.
- Develop wireless telemetry capabilities.
- Explore FPGA and microcontroller integration.

## Author

**David Hernandez**

Engineering Student

California State Polytechnic University, Pomona

[GitHub Profile](https://github.com/DavidHernandesz14) | [LinkedIn](https://www.linkedin.com/in/david-hernandez-238b4025a/)

---

*An independent engineering project demonstrating the integration of FPGA hardware, embedded communication protocols, digital signal processing, and real-time software monitoring.*

