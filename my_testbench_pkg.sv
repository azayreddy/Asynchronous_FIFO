`timescale 1ns/1ps


package my_testbench_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // THE FIX: Include the interface definition here, BEFORE any class that uses it.
//`include "interface.sv"

    // Include all the UVM component and object files.
    // NOTE: I am using the professional-grade versions of these files.
 
    `include "my_transaction.sv"
    `include "my_sequence.sv"
    `include "my_driver.sv"
    `include "my_monitor.sv"
    `include "my_agent.sv"
    `include "my_scoreboard.sv"
    `include "my_env.sv"
    `include "test1.sv" // This file contains your test classes

endpackage
