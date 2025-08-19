`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

// my_env.sv
// The environment is a higher-level container. It typically encapsulates one or
// more agents and components like scoreboards that are used for checking.

class fifo_env extends uvm_env;
    // Register this component with the UVM factory.
    `uvm_component_utils(fifo_env)

    // Handles to the sub-components.
    fifo_agent agent;
    fifo_scoreboard scoreboard;

    // Standard UVM constructor.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // The build_phase is for creating the agent and scoreboard.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = fifo_agent::type_id::create("agent", this);
        scoreboard = fifo_scoreboard::type_id::create("scoreboard", this);
    endfunction

    // The connect_phase is for wiring the components together.
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        // This is a critical connection. It wires the monitor's broadcast port
        // (`item_collected_port`) to the scoreboard's "inbox" (`item_collected_imp`).
        // Now, every transaction the monitor observes will be sent to the scoreboard for checking.
        agent.monitor.item_collected_port.connect(scoreboard.item_collected_imp);
    endfunction
endclass
