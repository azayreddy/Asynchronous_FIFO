// 
// This is the corrected driver that solves the deadlock problem.
// WHY IT'S BETTER: It uses the `peek()` and `get()` pattern instead of just `get_next_item()`.
// This allows each parallel task to inspect the next transaction without consuming it,
// ensuring that write transactions are only processed by the write task, and read
// transactions are only processed by the read task, thus avoiding the deadlock.
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

class fifo_driver extends uvm_driver#(fifo_item);
    `uvm_component_utils(fifo_driver)

    virtual FIFO_if vif;
	
  	 uvm_tlm_fifo#(fifo_item) write_fifo;
    uvm_tlm_fifo#(fifo_item) read_fifo;
  
  
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
       write_fifo = new("write_fifo", this);
        read_fifo  = new("read_fifo", this);
        if (!uvm_config_db#(virtual FIFO_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Could not get virtual interface handle for driver")
    endfunction
   task run_phase(uvm_phase phase);
        apply_reset();
        // Fork three parallel processes:
        // 1. The dispatcher (mail sorter)
        // 2. The write-side worker
        // 3. The read-side worker
        fork
            get_and_dispatch_items();
            drive_write_side();
            drive_read_side();
        join_none
    endtask

    // TASK 1: The Dispatcher (The Mail Sorter)
    // This is the ONLY task that communicates with the sequencer.
    task get_and_dispatch_items();
        forever begin
            fifo_item req;
            // It gets the next item, regardless of type.
            seq_item_port.get_next_item(req);
            
            // It inspects the item and sorts it into the correct mailbox.
            if (req.kind == fifo_item::WRITE) begin
                `uvm_info(get_type_name(), "Dispatcher: Got a WRITE, sending to write_fifo", UVM_HIGH)
                write_fifo.put(req);
            end else if (req.kind == fifo_item::READ) begin
                `uvm_info(get_type_name(), "Dispatcher: Got a READ, sending to read_fifo", UVM_HIGH)
                read_fifo.put(req);
            end
            // It immediately signals item_done because its job (dispatching) is complete.
            seq_item_port.item_done();
        end
    endtask

    // TASK 2: The Write-Side Worker
    // This task now only communicates with its private write_fifo.
    task drive_write_side();
        forever begin
            fifo_item req;
            // It waits for an item to arrive in its personal mailbox.
            write_fifo.get(req);

            @(vif.write_cb);
            while (vif.write_cb.wfull) begin
                `uvm_info(get_type_name(), "WRITE side: FIFO is full, waiting...", UVM_MEDIUM)
                @(vif.write_cb);
            end

            vif.write_cb.wdata <= req.wdata;
            vif.write_cb.winc  <= 1;
            @(vif.write_cb);
            vif.write_cb.winc <= 0;
        end
    endtask

    // TASK 3: The Read-Side Worker
    // This task now only communicates with its private read_fifo.
    task drive_read_side();
        forever begin
            fifo_item req;
            // It waits for an item to arrive in its personal mailbox.
            read_fifo.get(req);

            @(vif.read_cb);
            while (vif.read_cb.rempty) begin
                `uvm_info(get_type_name(), "READ side: FIFO is empty, waiting...", UVM_MEDIUM)
                @(vif.read_cb);
            end

            vif.read_cb.rinc <= 1;
            @(vif.read_cb);
            vif.read_cb.rinc <= 0;
        end
    endtask

    task apply_reset();
        `uvm_info(get_type_name(), "Applying reset...", UVM_NONE)
        @(vif.write_cb);
        @(vif.read_cb);
        vif.write_cb.wrst_n <= 0;
        vif.read_cb.rrst_n  <= 0;
        vif.write_cb.winc   <= 0;
        vif.read_cb.rinc    <= 0;
        repeat (5) @(vif.write_cb);
        vif.write_cb.wrst_n <= 1;
        vif.read_cb.rrst_n  <= 1;
        `uvm_info(get_type_name(), "Reset released.", UVM_NONE)
    endtask

endclass
