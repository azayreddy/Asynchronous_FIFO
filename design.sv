`timescale 1ns/1ps
`include "uvm_macros.svh"
import uvm_pkg::*;



// FIFO Interface: fifo_if.sv
// This interface bundles all signals for the FIFO and defines the roles
// for the DUT, Driver, and Monitor through clocking blocks and modports.

interface FIFO_if #(
    parameter DSIZE = 8,
    parameter ASIZE = 4
) (
    input bit wclk,
    input bit rclk
);

    // 1. Signal Declarations
    logic [DSIZE-1:0] wdata;
    logic [DSIZE-1:0] rdata;
    logic             winc;
    logic             rinc;
    logic             wfull;
    logic             rempty;
    logic             wrst_n;
    logic             rrst_n;

    // 2. Clocking Blocks (The Timing Rulebook)
    // Prevents race conditions by defining synchronous timing for driving and sampling.
    
    // Rulebook for the write-side signals
    clocking write_cb @(posedge wclk);
        default input #1step output #1ns;
        output wdata, winc, wrst_n;
        input  wfull;
    endclocking

    // Rulebook for the read-side signals
    clocking read_cb @(posedge rclk);
        default input #1step output #1ns;
        output rinc, rrst_n;
        input  rdata, rempty;
    endclocking

    // 3. Modports (The Job Descriptions / Permission Slips)

    // DUT Modport: Describes the DUT's pin directions.
    // Serves as a reference since the DUT code cannot be modified.
    modport DUT (
        input  wclk, wdata, winc, wrst_n,
        input  rclk, rinc, rrst_n,
        output rdata, wfull, rempty
    );

    // DRIVER Modport: Provides active, driving access to the interface
    // using the safe timing rules defined in the clocking blocks.
    modport DRIVER (
        clocking write_cb,
        clocking read_cb
    );

    // MONITOR Modport: Provides passive, read-only access to all signals.
    // This is the safest view for a component that should only ever observe.
    modport MONITOR (
        input wclk, rclk, winc, rinc, wdata, wfull, rempty, rdata, wrst_n, rrst_n
    );

endinterface



// design.sv
// This file should ONLY contain the DUT module definition.

   
module fifo_flat #(
    // --- Parameters ---
    parameter DSIZE = 8,   // Defines the width of the data bus (e.g., 8 bits, 32 bits).
    parameter ASIZE = 4    // Defines the width of the address bus for the internal memory.
                           // The depth of the FIFO will be 2^ASIZE.
) (
    // --- Outputs ---
    output [DSIZE-1:0] rdata,   // Data read from the FIFO. It's a wire for immediate access.
    output reg         wfull,   // Write Full Flag: Goes high when the FIFO cannot accept more data.
    output reg         rempty,  // Read Empty Flag: Goes high when there is no data to read from the FIFO.

    // --- Inputs ---
    input [DSIZE-1:0]  wdata,   // Data to be written into the FIFO.
    input              winc,    // Write Increment (Enable): A high pulse on this signal writes 'wdata' into the FIFO.
    input              wclk,    // Write Clock: The clock signal for the write operations.
    input              wrst_n,  // Write Reset (Active Low): Asynchronously resets the write-side logic.
    input              rinc,    // Read Increment (Enable): A high pulse on this signal reads data from the FIFO.
    input              rclk,    // Read Clock: The clock signal for the read operations.
    input              rrst_n   // Read Reset (Active Low): Asynchronously resets the read-side logic.
);

    //----------------------------------------------------------------
    // 1. Internal Signals Declaration
    //----------------------------------------------------------------

    // --- Memory Declarations ---
    localparam DEPTH = 1 << ASIZE;      // Calculate the total depth of the FIFO (e.g., 2^4 = 16 locations).
    reg [DSIZE-1:0] mem [0:DEPTH-1];    // Declare the actual memory array to store FIFO data.

    // --- Pointer and Status Flag Declarations ---
    // Write-side signals (controlled by wclk)
    reg  [ASIZE:0]   wptr;              // Write pointer (Gray code) for synchronization.
    reg  [ASIZE:0]   wbin;              // Write pointer (binary) for addressing memory.
    wire [ASIZE-1:0] waddr;             // The actual address used to write to the 'mem' array.
    wire [ASIZE:0]   wgray_next;        // The next value of the Gray code write pointer.
    wire             wfull_val;         // Internal signal to calculate the 'wfull' status.

    // Read-side signals (controlled by rclk)
    reg  [ASIZE:0]   rptr;              // Read pointer (Gray code) for synchronization.
    reg  [ASIZE:0]   rbin;              // Read pointer (binary) for addressing memory.
    wire [ASIZE-1:0] raddr;             // The actual address used to read from the 'mem' array.
    wire [ASIZE:0]   rgray_next;        // The next value of the Gray code read pointer.
    wire             rempty_val;        // Internal signal to calculate the 'rempty' status.

    // --- Pointer Synchronization Registers ---
    // These registers are used to safely pass the pointers across clock domains.
    // A two-stage synchronizer is used to reduce the chance of metastability.
    reg [ASIZE:0] wq1_rptr, wq2_rptr;   // Read pointer synchronized to the write clock domain.
    reg [ASIZE:0] rq1_wptr, rq2_wptr;   // Write pointer synchronized to the read clock domain.


    //----------------------------------------------------------------
    // 2. Write Pointer and Full Status Logic (Write Clock Domain)
    //----------------------------------------------------------------

    assign waddr = wbin[ASIZE-1:0];      // The write address is the lower part of the binary write pointer.
    // Calculate the next Gray code write pointer. It only increments if a write happens ('winc') and the FIFO is not full.
    assign wgray_next = ((wbin + (winc & ~wfull)) >> 1) ^ (wbin + (winc & ~wfull));
    // The FIFO is full if the next Gray code write pointer matches the synchronized read pointer (with MSBs inverted, a property of Gray code full condition).
    assign wfull_val = (wgray_next == {~wq2_rptr[ASIZE:ASIZE-1], wq2_rptr[ASIZE-2:0]});

    // This block manages the write-side pointers and full flag.
    always @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin              // Asynchronous reset for the write logic.
            wbin  <= 0;                 // Reset binary pointer to 0.
            wptr  <= 0;                 // Reset Gray code pointer to 0.
            wfull <= 1'b0;              // Reset full flag to false.
        end 
      else begin
            // On each clock edge, if there's a write request ('winc') and the FIFO is not full...
            wbin <= wbin + (winc & ~wfull); // ...increment the binary pointer.
            wptr <= wgray_next;         // ...update the Gray code pointer to its next value.
            wfull <= wfull_val;         // ...update the full flag.
        end
    end

    //----------------------------------------------------------------
    // 3. Read Pointer and Empty Status Logic (Read Clock Domain)
    //----------------------------------------------------------------

    assign raddr = rbin[ASIZE-1:0];      // The read address is the lower part of the binary read pointer.
    // Calculate the next Gray code read pointer. It only increments if a read happens ('rinc') and the FIFO is not empty.
    assign rgray_next = ((rbin + (rinc & ~rempty)) >> 1) ^ (rbin + (rinc & ~rempty));
    // The FIFO is empty if the next Gray code read pointer is the same as the synchronized write pointer.
    assign rempty_val = (rgray_next == rq2_wptr);

    // This block manages the read-side pointers and empty flag.
    always @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin              // Asynchronous reset for the read logic.
            rbin   <= 0;                // Reset binary pointer to 0.
            rptr   <= 0;                // Reset Gray code pointer to 0.
            rempty <= 1'b1;             // Reset empty flag to true (since FIFO is empty at reset).
        end else begin
            // On each clock edge, if there's a read request ('rinc') and the FIFO is not empty...
            rbin <= rbin + (rinc & ~rempty); // ...increment the binary pointer.
            rptr <= rgray_next;         // ...update the Gray code pointer to its next value.
            rempty <= rempty_val;       // ...update the empty flag.
        end
    end

    //----------------------------------------------------------------
    // 4. Pointer Synchronization Logic
    //----------------------------------------------------------------

    // This block synchronizes the read pointer from the read clock domain to the write clock domain.
    always @(posedge wclk or negedge wrst_n) begin
        if (!wrst_n) begin              // On reset...
            wq1_rptr <= 0;              // ...clear the first stage synchronizer register.
            wq2_rptr <= 0;              // ...clear the second stage synchronizer register.
        end else begin
            wq1_rptr <= rptr;           // First stage: Capture the read pointer.
            wq2_rptr <= wq1_rptr;       // Second stage: Capture the output of the first stage, providing a stable synchronized value.
        end
    end

    // This block synchronizes the write pointer from the write clock domain to the read clock domain.
    always @(posedge rclk or negedge rrst_n) begin
        if (!rrst_n) begin              // On reset...
            rq1_wptr <= 0;              // ...clear the first stage synchronizer register.
            rq2_wptr <= 0;              // ...clear the second stage synchronizer register.
        end else begin
            rq1_wptr <= wptr;           // First stage: Capture the write pointer.
            rq2_wptr <= rq1_wptr;       // Second stage: Capture the output of the first stage.
        end
    end

    //----------------------------------------------------------------
    // 5. Dual-Port Memory Logic
    //----------------------------------------------------------------

    // Memory Write Port: This logic writes data into the FIFO memory.
    always @(posedge wclk) begin
        // If there is a write request ('winc') and the FIFO is not full...
        if (winc && !wfull) begin
            mem[waddr] <= wdata;        // ...write the input data ('wdata') into the memory at the current write address ('waddr').
        end
    end

    // Memory Read Port (Combinational Read): This logic reads data from the FIFO memory.
    // 'rdata' is assigned directly from the memory location pointed to by 'raddr'.
    // This is a combinational read, meaning the output data changes as soon as the read address changes.
    assign rdata = mem[raddr];

endmodule