// my_agent.sv
// The agent is a container component. It encapsulates the driver, monitor, and
// sequencer, which together manage all aspects of a single interface protocol.
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

class fifo_agent extends uvm_agent;
    // Register this component with the UVM factory.
    `uvm_component_utils(fifo_agent)

    // Handles to the sub-components.
    fifo_driver driver;
    fifo_monitor monitor;
    uvm_sequencer#(fifo_item) sequencer;

    // Standard UVM constructor.
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // The build_phase is for creating sub-components.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        // The monitor is always created, as even a passive agent needs to observe.
        monitor = fifo_monitor::type_id::create("monitor", this);
        // The `is_active` variable is a built-in UVM flag. UVM_ACTIVE means the
        // agent should generate stimulus. UVM_PASSIVE means it should only watch.
        if (is_active == UVM_ACTIVE) begin
            // If the agent is active, create the driver and sequencer.
            driver = fifo_driver::type_id::create("driver", this);
            sequencer = uvm_sequencer#(fifo_item)::type_id::create("sequencer", this);
        end
    endfunction

    // The connect_phase is for wiring up the sub-components.
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        // If the agent is active, connect the driver's sequence port to the
        // sequencer's export. This allows sequences to send items to the driver.
        if (is_active == UVM_ACTIVE) begin
            driver.seq_item_port.connect(sequencer.seq_item_export);
        end
    endfunction
endclass
