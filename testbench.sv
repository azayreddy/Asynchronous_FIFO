
`timescale 1ns/1ps


// 2) Pull in everything from uvm_pkg:
import uvm_pkg::*;
`include "uvm_macros.svh"
`include "my_testbench_pkg.sv"
import my_testbench_pkg::*;



//Testbench top 


module top;
  logic wclk;
  logic rclk;
  
//interface instantiatioin
 FIFO_if #(.DSIZE(8), .ASIZE(4)) Fif (
        .wclk(wclk),
        .rclk(rclk)
    );
  
//Design instantiation
  fifo_flat #(.DSIZE(8), .ASIZE(4)) dut1(
  
    .wclk(Fif.wclk),
    .rclk(Fif.rclk),
    .wrst_n(Fif.wrst_n),
    .rrst_n(Fif.rrst_n),
    
    .wdata(Fif.wdata),
    .rdata(Fif.rdata),
    
    .rempty(Fif.rempty),
    .wfull(Fif.wfull),
    
    .winc(Fif.winc),
    .rinc(Fif.rinc)
    
  );
  
 // ----------------------------------------------------------------
    // 1. Clock Parameters and Signals
    // ----------------------------------------------------------------
    localparam WCLK_PERIOD = 10; // 100 MHz
    localparam RCLK_PERIOD = 8;  // 125 MHz


    // ----------------------------------------------------------------
    // 2. Clock Generation
    // ----------------------------------------------------------------
    // Generate the 100 MHz clock for the write/AXI side
    initial begin
        wclk = 0;
        forever #(WCLK_PERIOD / 2) wclk = ~wclk;
    end

    // Generate the 125 MHz clock for the read/SRAM side
    initial begin
        rclk = 0;
        forever #(RCLK_PERIOD / 2) rclk = ~rclk;
    end
  
  //////////////////////////////////////////////////////////////////////////////// 
 /* 
  initial
    begin
      Fif.winc=0;
      Fif.rinc=0;
    end
  */
 
  initial begin
  // THE FIX: Use explicit, type-safe `set` calls.
        // We put the DRIVER handle into the database for the driver to find.
    uvm_config_db#(virtual FIFO_if)::set(null, "*", "vif", Fif);

       
        
        // Start the UVM test.
        // IMPORTANT: Your test class is named 'test1', so you must run 'test1'.
      
          `uvm_info("TOP","Entered tb top",UVM_NONE)
    run_test("fifo_base_test");
   // run_test();
       // #1000;
       // $finish();
   end
//  $dumpfile("dump.vcd"); $dumpvars;
  initial
    begin
      $dumpfile("dump.vcd");
      $dumpvars(0,top);
    end
endmodule

