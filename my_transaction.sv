// my_transaction.sv
// This class defines the fundamental unit of data transfer between the
// sequencer and the driver. It represents a single, abstract operation.
`timescale 1ns/1ps
// 1) Tell compiler where to find uvm_pkg:
`include "uvm_macros.svh"

// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;

class fifo_item extends uvm_sequence_item;

    // Defines the two possible kinds of operations: a WRITE or a READ.
    // Using an enum makes the code more readable and less error-prone than using magic numbers.
    typedef enum { WRITE, READ } kind_e;

    // --- Data Members ---
    // These are the properties of our transaction.
    rand kind_e kind;        // The type of operation (WRITE or READ), randomized by default.
    rand logic [7:0] wdata; // Data to be written. It's randomized for write operations.
    logic [7:0] rdata;      // Data that was read from the DUT. This is a result, so it's not randomized.

    // --- UVM Factory Registration and Fields ---
    // `uvm_object_utils_begin/end`: Registers this class with the UVM factory, allowing it to be created by name.
    // `uvm_field_*`: Registers the class properties with the UVM automation macros for printing, copying, comparing, etc.
    `uvm_object_utils_begin(fifo_item)
        `uvm_field_enum(kind_e, kind, UVM_ALL_ON)
        `uvm_field_int(wdata, UVM_ALL_ON)
        `uvm_field_int(rdata, UVM_ALL_ON)
    `uvm_object_utils_end

    // --- Constraints ---
    // Constraints guide the randomization process to generate legal and interesting stimulus.
    // This constraint ensures that `wdata` is only randomized when the transaction is a WRITE.
    constraint c_wdata {
        // The `->` operator means "implies".
        (kind == WRITE) -> (wdata inside {[0:255]}); // If kind is WRITE, then wdata must be in this range.
        (kind == READ)  -> (wdata == 0);             // If kind is READ, force wdata to 0 since it's not used.
    }

    // --- Constructor ---
    // The `new` function is called when an object of this class is created.
    function new(string name = "fifo_item");
        // `super.new(name)` calls the constructor of the parent class (uvm_sequence_item).
        super.new(name);
    endfunction

endclass
