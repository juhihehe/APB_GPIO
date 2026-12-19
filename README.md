# APB4-Based GPIO Controller

## Overview

This project implements an AMBA APB4-compatible General Purpose Input/Output (GPIO) controller using Verilog HDL. It provides a memory-mapped interface for configuring GPIO pins, controlling output values, reading input values, and managing interrupt configurations.

A SystemVerilog self-checking testbench is developed to verify the functionality of the controller using reusable APB transactions, a register reference model, and automated checking.

## Features

### 1. APB4 Interface
- Implements the APB4 communication protocol.
- Supports read and write transactions.
- Handles setup and access phases.
- Supports programmable wait states through `PREADY`.
- Supports byte-level write control using `PSTRB`.
- Generates error responses using `PSLVERR`.

### 2. GPIO Functionality
- Configurable GPIO direction using the direction register.
- Supports GPIO input and output operations.
- Provides dedicated SET, CLEAR, and TOGGLE operations.
- Supports configurable GPIO output enable signals.

### 3. Interrupt Configuration
- Supports interrupt enable configuration.
- Provides interrupt type and polarity configuration.
- Generates an interrupt output based on configured conditions.

### 4. Memory-Mapped Register Interface

| Register | Offset | Description |
|---|---:|---|
| GPIO_DIR | 0x00 | Configures GPIO direction |
| GPIO_OUT | 0x04 | Controls GPIO output values |
| GPIO_IN | 0x08 | Reads GPIO input values |
| GPIO_SET | 0x0C | Sets selected GPIO output bits |
| GPIO_CLR | 0x10 | Clears selected GPIO output bits |
| GPIO_TGL | As defined in RTL | Toggles selected GPIO output bits |
| INT_EN | As defined in RTL | Interrupt enable configuration |
| INT_TYPE | As defined in RTL | Interrupt type configuration |
| INT_POL | As defined in RTL | Interrupt polarity configuration |
| INT_STATUS | As defined in RTL | Interrupt status |
| ID_REG | As defined in RTL | Peripheral identification |

*Note: Confirm the remaining register offsets against the RTL register decoder before publishing.*

## Verification Environment

A self-checking SystemVerilog testbench is developed to verify the controller's functionality.

### Verification Features

- Reusable APB read and write transaction tasks.
- Independent register reference model for expected-value generation.
- Automated checking of DUT outputs against expected behaviour.
- Directed testing of GPIO registers and operations.
- Randomized testing of selected register operations.
- Verification of reset behaviour and register access permissions.
- Testing of invalid addresses and misaligned accesses.
- Verification of byte-strobe handling and programmable wait states.
- Interrupt-related functional checks.

### Testbench Architecture

The verification environment follows this basic structure:

```text
             SystemVerilog Testbench
                       |
          +------------+------------+
          |                         |
     APB Transaction            Reference
        Tasks                     Model
          |                         |
          v                         v
       APB Bus  <------------> Expected Values
          |
          v
     APB4 GPIO DUT
          |
          v
     GPIO Outputs
          |
          v
    Automated Checking
```

## Tools and Technologies

- **HDL:** Verilog
- **Verification:** SystemVerilog
- **Simulation:** ModelSim / QuestaSim
- **Protocol:** AMBA APB4
- **Concepts:** Memory-Mapped Registers, Bus Protocols, RTL Design, Reference Models, Scoreboarding, Functional Verification

## Project Structure

```text
APB_GPIO/
│
├── rtl/
│   └── apb_gpio.v
│
├── testbench/
│   └── apb_gpio_test.sv
│
└── README.md
```

*Update the filenames and folder structure to match your actual GitHub repository.*

## Learning Outcomes

Through this project, I gained practical experience in:

- Understanding and implementing the APB4 protocol.
- Designing memory-mapped peripheral registers.
- Developing reusable SystemVerilog verification tasks.
- Building an independent reference model.
- Using automated checking to identify functional mismatches.
- Understanding the interaction between RTL design and functional verification.

## Conclusion

This project demonstrates the design and functional verification of an APB4-based GPIO peripheral, combining bus protocol implementation, configurable GPIO operations, interrupt functionality, and a self-checking verification environment.
