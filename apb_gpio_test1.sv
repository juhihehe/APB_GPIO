
`timescale 1ns/1ps

module apb_gpio_test;

  localparam int WAIT_CYCLES = 3;
  localparam int LIMIT = WAIT_CYCLES + 10;

  localparam logic [31:0] ID_VALUE = 32'hA9B0_0100;

  // Register addresses
  localparam logic [7:0] GPIO_DIR   = 8'h00;
  localparam logic [7:0] GPIO_OUT   = 8'h04;
  localparam logic [7:0] GPIO_IN    = 8'h08;
  localparam logic [7:0] GPIO_SET   = 8'h0C;
  localparam logic [7:0] GPIO_CLR   = 8'h10;
  localparam logic [7:0] GPIO_TGL   = 8'h14;
  localparam logic [7:0] INT_EN     = 8'h18;
  localparam logic [7:0] INT_TYPE   = 8'h1C;
  localparam logic [7:0] INT_POL    = 8'h20;
  localparam logic [7:0] INT_STATUS = 8'h24;
  localparam logic [7:0] ID_REG     = 8'h28;


  logic pclk;
  logic presetn;

  logic psel;
  logic penable;
  logic pwrite;

  logic [7:0] paddr;
  logic [31:0] pwdata;
  logic [2:0] pprot;
  logic [3:0] pstrb;

  logic pready;
  logic pslverr;
  logic [31:0] prdata;


  logic [7:0] gpio_out;
  logic [7:0] gpio_oe;
  logic [7:0] gpio_in;

  logic irq;



  logic [7:0] model_dir;
  logic [7:0] model_out;

  logic [7:0] model_int_en;
  logic [7:0] model_int_type;
  logic [7:0] model_int_pol;

  int checks = 0;
  int errors = 0;

 

  apb_gpio #(
    .WAIT_CYCLES(WAIT_CYCLES),
    .ID_VALUE(ID_VALUE)
  ) dut (
    .pclk(pclk),
    .presetn(presetn),

    .psel(psel),
    .penable(penable),
    .pwrite(pwrite),

    .paddr(paddr),
    .pwdata(pwdata),
    .pprot(pprot),
    .pstrb(pstrb),

    .pready(pready),
    .pslverr(pslverr),
    .prdata(prdata),

    .gpio_out(gpio_out),
    .gpio_oe(gpio_oe),
    .gpio_in(gpio_in),

    .irq(irq)
  );

  


  initial begin
    pclk = 0;
    forever #5 pclk = ~pclk;
  end

 
  task automatic check(
    input string name,
    input logic [31:0] actual,
    input logic [31:0] expected
  );

    checks++;

    if (actual !== expected) begin

      $display(
        "FAIL: %s | Actual=%h Expected=%h",
        name, actual, expected
      );

      errors++;

    end

  endtask

 

  function automatic logic [31:0] model_read(
    input logic [7:0] addr
  );

    case (addr)

      GPIO_DIR:
        model_read = model_dir;

      GPIO_OUT:
        model_read = model_out;

      GPIO_IN:
        model_read = gpio_in;

      INT_EN:
        model_read = model_int_en;

      INT_TYPE:
        model_read = model_int_type;

      INT_POL:
        model_read = model_int_pol;

      ID_REG:
        model_read = ID_VALUE;

      default:
        model_read = 32'h0000_0000;

    endcase

  endfunction

 
  task automatic model_write(
    input logic [7:0] addr,
    input logic [31:0] data,
    input logic [3:0] strb
  );

    if (strb[0]) begin

      case (addr)

        GPIO_DIR:
          model_dir = data[7:0];

        GPIO_OUT:
          model_out = data[7:0];

        GPIO_SET:
          model_out = model_out | data[7:0];

        GPIO_CLR:
          model_out = model_out & ~data[7:0];

        GPIO_TGL:
          model_out = model_out ^ data[7:0];

        INT_EN:
          model_int_en = data[7:0];

        INT_TYPE:
          model_int_type = data[7:0];

        INT_POL:
          model_int_pol = data[7:0];

        default: ;

      endcase

    end

  endtask



  task automatic check_gpio_outputs;

    check(
      "GPIO_DIR output",
      {24'b0, gpio_oe},
      {24'b0, model_dir}
    );

    check(
      "GPIO_OUT output",
      {24'b0, gpio_out},
      {24'b0, model_out}
    );

  endtask

 

  task automatic apb_transfer(

    input logic [7:0] addr,
    input logic [31:0] data,
    input logic write,
    input logic [3:0] strb,

    output logic [31:0] read_data,
    output logic transfer_error

  );

    int cycles;

    begin

      cycles = 0;
      read_data = 0;
      transfer_error = 0;

      // SETUP PHASE

      @(negedge pclk);

      psel    = 1;
      penable = 0;

      paddr   = addr;
      pwrite  = write;
      pwdata  = data;
      pstrb   = strb;

      // ACCESS PHASE

      @(negedge pclk);

      penable = 1;

      // WAIT FOR PREADY

      do begin

        @(posedge pclk);

        #1;

        cycles++;

      end while (
        (pready !== 1'b1) &&
        (cycles < LIMIT)
      );

      if (pready !== 1'b1) begin

        $display(
          "TIMEOUT: Address = %h",
          addr
        );

        errors++;

        transfer_error = 1'b1;

      end

      else begin

        read_data = prdata;
        transfer_error = pslverr;

      end

      // IDLE PHASE

      @(negedge pclk);

      psel    = 0;
      penable = 0;
      pwrite  = 0;
      pstrb   = 0;

    end

  endtask



  task automatic apb_write(

    input logic [7:0] addr,
    input logic [31:0] data,
    input logic [3:0] strb,
    input logic expected_error

  );

    logic [31:0] unused;
    logic got_error;

    begin

      apb_transfer(
        addr,
        data,
        1'b1,
        strb,
        unused,
        got_error
      );

      check(
        "WRITE ERROR RESPONSE",
        {31'b0, got_error},
        {31'b0, expected_error}
      );

      

      if (!got_error && !expected_error) begin

        model_write(addr, data, strb);

        check_gpio_outputs();

      end

    end

  endtask



  task automatic apb_read(

    input logic [7:0] addr,
    input logic expected_error

  );

    logic [31:0] actual_data;
    logic got_error;
    logic [31:0] expected_data;

    begin

      expected_data = model_read(addr);

      apb_transfer(
        addr,
        32'd0,
        1'b0,
        4'h0,
        actual_data,
        got_error
      );

      check(
        "READ ERROR RESPONSE",
        {31'b0, got_error},
        {31'b0, expected_error}
      );

      if (!expected_error && !got_error) begin

        check(
          $sformatf("READ REGISTER %02h", addr),
          actual_data,
          expected_data
        );

      end

    end

  endtask

 

  task automatic do_reset;

    begin

      @(negedge pclk);

      presetn = 0;

      psel = 0;
      penable = 0;
      pwrite = 0;

      paddr = 0;
      pwdata = 0;
      pstrb = 0;
      pprot = 0;

      gpio_in = 0;

      // Reset reference model

      model_dir = 0;
      model_out = 0;

      model_int_en = 0;
      model_int_type = 0;
      model_int_pol = 0;

      repeat (3)
        @(posedge pclk);

      @(negedge pclk);

      presetn = 1;

      repeat (2)
        @(posedge pclk);

    end

  endtask

  
  task automatic test_basic_registers;

    begin

      $display("\n--- BASIC REGISTER TEST ---");

      // GPIO DIR

      apb_write(GPIO_DIR, 32'hA5, 4'hF, 0);
      apb_read(GPIO_DIR, 0);

      // GPIO OUT

      apb_write(GPIO_OUT, 32'h3C, 4'hF, 0);
      apb_read(GPIO_OUT, 0);

      // GPIO SET

      apb_write(GPIO_SET, 32'hC0, 4'hF, 0);
      apb_read(GPIO_OUT, 0);

      // GPIO CLR

      apb_write(GPIO_CLR, 32'h30, 4'hF, 0);
      apb_read(GPIO_OUT, 0);

      // GPIO TOGGLE

      apb_write(GPIO_TGL, 32'hF0, 4'hF, 0);
      apb_read(GPIO_OUT, 0);

      // INTERRUPT REGISTERS

      apb_write(INT_EN, 32'h0F, 4'hF, 0);
      apb_read(INT_EN, 0);

      apb_write(INT_TYPE, 32'h03, 4'hF, 0);
      apb_read(INT_TYPE, 0);

      apb_write(INT_POL, 32'h05, 4'hF, 0);
      apb_read(INT_POL, 0);

      // ID REGISTER

      apb_read(ID_REG, 0);

    end

  endtask

 

  task automatic test_access_permissions;

    begin

      $display("\n--- ACCESS PERMISSION TEST ---");

      // GPIO_IN is read-only.

      apb_read(GPIO_IN, 0);
      apb_write(GPIO_IN, 32'hFF, 4'hF, 1);

      // ID register is read-only.

      apb_write(ID_REG, 32'h1234, 4'hF, 1);

      // SET, CLR and TGL are write-only.

      apb_read(GPIO_SET, 1);
      apb_read(GPIO_CLR, 1);
      apb_read(GPIO_TGL, 1);

    end

  endtask

  task automatic test_byte_strobes;

    begin

      $display("\n--- BYTE STROBE TEST ---");

      apb_write(GPIO_OUT, 32'h00000055, 4'hF, 0);
      apb_read(GPIO_OUT, 0);

      // Zero strobe

      apb_write(GPIO_OUT, 32'h000000AA, 4'h0, 0);
      apb_read(GPIO_OUT, 0);

      // Lane zero

      apb_write(GPIO_OUT, 32'h00000033, 4'h1, 0);
      apb_read(GPIO_OUT, 0);

      // Upper lanes only

      apb_write(GPIO_OUT, 32'h000000CC, 4'hE, 0);
      apb_read(GPIO_OUT, 0);

    end

  endtask

  
  task automatic test_random_registers;

    logic [7:0] random_data;

    int i;

    begin

      $display("\n--- RANDOM REGISTER TEST ---");

      for (i = 0; i < 50; i++) begin

        random_data = $urandom_range(0, 255);

        apb_write(
          GPIO_OUT,
          {24'b0, random_data},
          4'hF,
          0
        );

        apb_read(GPIO_OUT, 0);

      end

    end

  endtask

 
  task automatic test_invalid_addresses;

    begin

      $display("\n--- INVALID ADDRESS TEST ---");

      apb_read(8'h2C, 1);
      apb_write(8'h2C, 32'h1, 4'hF, 1);

      apb_read(8'h01, 1);
      apb_write(8'h05, 32'hFF, 4'hF, 1);

    end

  endtask

  initial begin

    // Initialize signals

    presetn = 0;

    psel = 0;
    penable = 0;
    pwrite = 0;

    paddr = 0;
    pwdata = 0;
    pstrb = 0;
    pprot = 0;

    gpio_in = 0;

    model_dir = 0;
    model_out = 0;

    model_int_en = 0;
    model_int_type = 0;
    model_int_pol = 0;

    // Reset

    do_reset();

    check_gpio_outputs();

    // Run tests

    test_basic_registers();

    test_access_permissions();

    test_byte_strobes();

    test_random_registers();

    test_invalid_addresses();

    $display("\n================================");
    $display("       VERIFICATION REPORT");
    $display("================================");

    $display("Total checks : %0d", checks);
    $display("Total errors : %0d", errors);

    if (errors == 0)
      $display("RESULT: TEST PASSED");
    else
      $display("RESULT: TEST FAILED");

    $display("================================");

    #20;

    $finish;

  end

endmodule
