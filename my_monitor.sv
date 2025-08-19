// my_monitor.sv
// This component's job is to passively observe the interface signals,
// reconstruct transactions based on the protocol, and broadcast them
// to other components (like the scoreboard) for checking.
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

class fifo_monitor extends uvm_monitor;
    // Register this component with the UVM factory.
    `uvm_component_utils(fifo_monitor)

    // A handle to the virtual interface, restricted by the MONITOR modport (read-only).
    virtual FIFO_if vif;

    // An analysis port is a broadcast mechanism. Anything connected to this port
    // will receive a copy of the transactions the monitor writes to it.
    uvm_analysis_port#(fifo_item) item_collected_port;

    // Standard UVM constructor.
    function new(string name, uvm_component parent);
        super.new(name, parent);
        // The analysis port must be created in the constructor.
        item_collected_port = new("item_collected_port", this);
    endfunction

    // The build_phase is used to get the interface handle.
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual FIFO_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Could not get virtual interface handle")
    endfunction

    // The run_phase contains the main logic.
    task run_phase(uvm_phase phase);
        // Use `fork...join_none` to launch two parallel, non-blocking processes
        // to monitor both asynchronous clock domains simultaneously.
        fork
            monitor_write_side();
            monitor_read_side();
         // log_status_signals();
        join_none
    endtask

    // This task is a continuous loop dedicated to watching the WRITE clock domain.
    task monitor_write_side();
        // `forever @(posedge vif.wclk)` will execute the loop body on every positive wclk edge.
        forever @(posedge vif.wclk) begin
            // We identify a valid write transaction if `winc` is high, we are not in reset,
            // and the FIFO was not full (a write to a full FIFO is a protocol violation
            // that the driver should prevent, but the monitor just observes valid transfers).
            if (vif.winc && vif.wrst_n && !vif.wfull) begin
                // If a valid write is observed, create a new transaction object.
                fifo_item item = fifo_item::type_id::create("item");
                // Set the transaction kind to WRITE.
                item.kind = fifo_item::WRITE;
                // Capture the data from the bus.
                item.wdata = vif.wdata;
                // Log the observation for debugging.
                `uvm_info(get_type_name(), $sformatf("Observed WRITE: data=0x%h", item.wdata), UVM_NONE)
                // Broadcast the completed transaction via the analysis port.
                item_collected_port.write(item);
            end
        end
    endtask

    // This task is a continuous loop dedicated to watching the READ clock domain.
    task monitor_read_side();
        // `forever @(posedge vif.rclk)` will execute the loop body on every positive rclk edge.
        forever @(posedge vif.rclk) begin
            // We identify a valid read if `rinc` is high and we are not in reset,
            // and the FIFO was not empty.
            if (vif.rinc && vif.rrst_n && !vif.rempty) begin
                // Create a new transaction object.
                fifo_item item = fifo_item::type_id::create("item");
                // Set the transaction kind to READ.
                item.kind = fifo_item::READ;
                // IMPORTANT: For a synchronous read, the data appears on the output
                // in the cycle AFTER the read enable (`rinc`) is asserted.
                // So, we wait for one more clock cycle before sampling `rdata`.
                //@(posedge vif.rclk);
                item.rdata = vif.rdata; // Now we sample the resulting read data.
                // Log the observation.
                `uvm_info(get_type_name(), $sformatf("Observed READ: data=0x%h", item.rdata), UVM_NONE)
                // Broadcast the transaction.
                item_collected_port.write(item);
            end
        end
    endtask
      
    task log_status_signals();
        forever @(posedge vif.rclk) begin
            `uvm_info("STATUS_LOG", $sformatf("Cycle(rclk): rempty=%b, wfull=%b", vif.rempty, vif.wfull), UVM_NONE)
        end
    endtask

endclass

