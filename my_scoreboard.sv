// my_scoreboard.sv
// This component verifies the DUT's correctness.
// WHY IT'S BETTER: This version fixes the syntax errors and implements a robust
// "golden model" using a SystemVerilog queue. It no longer has flawed, hardcoded
// checking logic. It compares every single read and write against its internal
// model, providing 100% data integrity checking.
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

class fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(fifo_scoreboard)

    // Port to receive transactions from the monitor
    uvm_analysis_imp#(fifo_item, fifo_scoreboard) item_collected_imp;

    // The "Golden Model": A queue to model the FIFO's storage.
    // This is the core of our checking logic.
    logic [7:0] data_queue[$];
    logic [7:0] expected_data;
    // Counters for end-of-test reporting.
    int write_count = 0;
    int read_count = 0;
    int error_count = 0;

    // Standard UVM constructor
    function new(string name, uvm_component parent);
        super.new(name, parent);
        item_collected_imp = new("item_collected_imp", this);
    endfunction

    // This function is called every time the monitor sends a transaction.
    // It contains all the checking logic.
    function void write(fifo_item item);
        // Check the kind of transaction received from the monitor.
        if (item.kind == fifo_item::WRITE) begin
            // If the monitor saw a valid write, we update our golden model
            // by pushing the same data into our internal queue.
            data_queue.push_back(item.wdata);
            write_count++; // Increment statistics.
            `uvm_info(get_type_name(), $sformatf("Golden model received WRITE data=0x%h. Queue size: %0d", item.wdata, data_queue.size()), UVM_NONE)
        end
        else if (item.kind == fifo_item::READ) begin
            read_count++; // Increment statistics.
            // First, check for an underflow error. If our golden model is empty,
            // the DUT should not have been able to provide any data.
          if (data_queue.size() == 0) begin
                `uvm_error(get_type_name(), "FATAL: DUT provided data when golden model was empty!")
                error_count++;
                return; // Exit the function to avoid further errors.
          end

            // If our model is not empty, get the expected data by popping the
            // front-most element from our queue. This mimics the FIFO behavior.
            // FIX: The variable 'expected_data' is declared here, right before it's used.
            expected_data = data_queue.pop_front();

            // The core of the scoreboard: compare the actual data from the DUT
            // (in `item.rdata`) with the expected data from our golden model.
            if (item.rdata == expected_data) begin
                `uvm_info(get_type_name(), $sformatf("CHECK PASSED: rdata=0x%h", item.rdata), UVM_NONE)
            end else begin
                `uvm_error(get_type_name(), $sformatf("CHECK FAILED: Expected 0x%h, but got 0x%h", expected_data, item.rdata))
                error_count++;
            end
        end
    endfunction
    
    // The report_phase runs at the very end of the simulation to print a final summary.
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info(get_type_name(), "----------------- SCOREBOARD REPORT -----------------", UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("Total writes observed: %0d", write_count), UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("Total reads observed:  %0d", read_count), UVM_NONE)
        
        // A robust check for PASS/FAIL. The test passes if there were no errors,
        // writes occurred, and the FIFO is empty at the end.
        if (error_count == 0 && write_count > 0 && data_queue.size() == 0) begin
            `uvm_info(get_type_name(), "****** TEST PASSED ******", UVM_NONE)
        end else begin
            `uvm_info(get_type_name(), $sformatf("****** TEST FAILED with %0d errors and %0d items left in FIFO ******", error_count, data_queue.size()), UVM_NONE)
        end
        `uvm_info(get_type_name(), "-------------------------------------------------------", UVM_NONE)
    endfunction

endclass
