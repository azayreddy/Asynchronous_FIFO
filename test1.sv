// fifo_base_test.sv
// The test class is the top-level controller for a specific test scenario.
// It builds the test environment and starts the root sequence(s).
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

class fifo_base_test extends uvm_test;
    `uvm_component_utils(fifo_base_test)

    fifo_env env;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = fifo_env::type_id::create("env", this);
    endfunction

    // ADDED: This function prints the testbench hierarchy for debugging.
    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
      `uvm_info(get_type_name(), "Printing the testbench topology:", UVM_NONE)
        // uvm_top is the root of the UVM component tree.
        uvm_top.print_topology();
    endfunction

    task run_phase(uvm_phase phase);
        // Create the specific sequence objects we will run in this test.
        fifo_fill_seq fill_seq = fifo_fill_seq::type_id::create("fill_seq");
        fifo_read_seq read_seq = fifo_read_seq::type_id::create("read_seq");

        // Raise a UVM objection to prevent test from ending prematurely
        phase.raise_objection(this);
        
        `uvm_info(get_type_name(), "Test Started: Filling the FIFO", UVM_NONE)
        // Start the 'fill_seq' on the agent's sequencer. This is a blocking call;
        // execution will not proceed past this line until the sequence is finished.
        fill_seq.start(env.agent.sequencer);

        #200ns; // Wait some time before starting to read

        `uvm_info(get_type_name(), "Now, reading 16 items from the FIFO", UVM_NONE)
        // Before running the read sequence, we randomize it with an inline constraint
        // to set its `num_reads` property to exactly 16.
        if (!read_seq.randomize() with { read_seq.num_reads == 16; })
             `uvm_error("RANDFAIL", "read_seq randomization failed")
        // Start the configured read sequence.
        read_seq.start(env.agent.sequencer);

        #200ns; // Wait for all read activity to finish

        // Drop the UVM objection. Once all objections in the simulation are dropped,
        // the UVM phases will proceed to shutdown and the simulation will end gracefully.
        phase.drop_objection(this);
    endtask

endclass

// A second, more advanced test that inherits from our base test.
class fifo_stress_test extends fifo_base_test;
    `uvm_component_utils(fifo_stress_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        // Create the stress sequence.
        fifo_stress_seq stress = fifo_stress_seq::type_id::create("stress");
        // Raise the objection for this test.
        phase.raise_objection(this);
        `uvm_info(get_type_name(), "Starting Stress Test", UVM_NONE)
        // Start the stress sequence.
        stress.start(env.agent.sequencer);
        // Allow a longer time for this more complex sequence to run.
        #500ns;
        // Drop the objection to end the test.
        phase.drop_objection(this);
    endtask
endclass
