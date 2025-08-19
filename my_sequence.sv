// my_sequence.sv
// This file contains a library of sequences. Sequences are objects that generate
// streams of transaction items (`fifo_item`) to create meaningful stimulus scenarios.
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

// A base sequence class. Other sequences will extend this. It's good practice for
// applying common settings or constraints, though it's empty here.
class fifo_base_seq extends uvm_sequence#(fifo_item);
    `uvm_object_utils(fifo_base_seq)
    function new(string name="fifo_base_seq");
        super.new(name);
    endfunction
endclass

// A targeted sequence whose only job is to fill the FIFO completely.
class fifo_fill_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_fill_seq)
    function new(string name="fifo_fill_seq");
        super.new(name);
    endfunction

    // The `body` task contains the main logic of the sequence.
    task body();
        `uvm_info(get_type_name(), "Starting: Fill FIFO sequence", UVM_NONE)
        // The FIFO depth is 16 (2^ASIZE where ASIZE=4).
      repeat (16) begin
            // `uvm_do_with` is a macro that creates, randomizes, and sends a transaction.
            // The `with { ... }` block adds a temporary, inline constraint.
            // Here, we force the transaction's `kind` to be WRITE.
            `uvm_do_with(req, { req.kind == fifo_item::WRITE; })
        end
        `uvm_info(get_type_name(), "Finished: Fill FIFO sequence", UVM_NONE)
    endtask
endclass

// A targeted sequence to read a specific number of items from the FIFO.
class fifo_read_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_read_seq)
    // This sequence has a property, `num_reads`, which can be randomized.
    rand int num_reads;
    // This constraint ensures `num_reads` gets a legal value when randomized.
    constraint c1 { num_reads > 0; num_reads <= 16; }

    function new(string name="fifo_read_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), $sformatf("Starting: Read %0d items", num_reads), UVM_NONE)
        // Loop for the randomized number of reads.
      repeat (num_reads) begin
            // Use an inline constraint to force the transaction's `kind` to be READ.
        `uvm_info(get_type_name(), "entred the repeat,now going for UVM do with...read_seq", UVM_MEDIUM)

            `uvm_do_with(req, { req.kind == fifo_item::READ; })
        end
        `uvm_info(get_type_name(), "Finished: Read sequence", UVM_MEDIUM)
    endtask
endclass

// A more advanced sequence to stress the asynchronous CDC logic.
class fifo_stress_seq extends fifo_base_seq;
    `uvm_object_utils(fifo_stress_seq)
    function new(string name="fifo_stress_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Starting: Simultaneous write/read stress sequence", UVM_NONE)
        // `fork...join` creates two parallel threads of execution within the sequence.
        fork
            // Process 1: Continuously generate WRITE transactions.
            begin
                repeat(25) `uvm_do_with(req, { req.kind == fifo_item::WRITE; })
            end
            // Process 2: Continuously generate READ transactions.
            begin
                // Add a small, arbitrary delay to de-synchronize the start of the read
                // stream from the write stream, creating more interesting timing scenarios.
                #50ns;
                repeat(25) `uvm_do_with(req, { req.kind == fifo_item::READ; })
            end
        join // The `join` keyword waits for both forked processes to complete.
        `uvm_info(get_type_name(), "Finished: Stress sequence", UVM_NONE)
    endtask
endclass
