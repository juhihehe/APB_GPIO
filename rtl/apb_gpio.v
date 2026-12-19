 module apb_gpio #(parameter WAIT_CYCLES=0, parameter [31:0] ID_VALUE=32'hA9B0_0100)
    (input pclk,
     input presetn,
     input penable,
     input psel,
     input [7:0]paddr,
     input pwrite,
     input [31:0]pwdata,
     input [2:0]pprot,
     input [3:0]pstrb,
     output pready,
     output pslverr,
     output reg [31:0]prdata,
 
     output [7:0]gpio_out,
     output [7:0]gpio_oe,
     input [7:0]gpio_in,
     output irq
 );
 
 localparam [7:0]GPIO_DIR=8'h00;
 localparam [7:0]GPIO_OUT=8'h04;
 localparam [7:0]GPIO_IN=8'h08;
 localparam [7:0]GPIO_SET=8'h0C;
 localparam [7:0]GPIO_CLR=8'h10;
 localparam [7:0]GPIO_TGL=8'h14;
 localparam [7:0]INT_EN=8'h18;
 localparam [7:0]INT_TYPE=8'h1C;
 localparam [7:0]INT_POL=8'h20;
 localparam [7:0]INT_STATUS=8'h24;
 localparam [7:0]ID_REG=8'h28;
 
 reg [7:0]gpio_dir_reg;
 reg [7:0]gpio_out_reg;
 reg [7:0]int_en_reg;
 reg [7:0]int_pol_reg;
 reg [7:0]int_type_reg;
 
 reg[7:0]reg_gpio_in;
 reg[7:0]reg_gpio_sync;
 reg[7:0]reg_gpio_prev;
 
 
 wire apb_access;
 assign apb_access=psel&&penable;
 
 reg [7:0]wait_cnt;
 assign pready=(wait_cnt>=WAIT_CYCLES);
 
 wire transfer_complete;
 assign transfer_complete=apb_access&&pready;
 
 wire misaligned;
 assign misaligned=|(paddr[1:0]);

 reg addr_ok_rd;
 reg addr_ok_wr;
 
//WAIT CYCLES COUNT FOR P READY
 always@(posedge pclk or negedge presetn)begin
 if(!presetn)begin
 wait_cnt<=8'd0;
 end else if(apb_access&!pready) begin
 wait_cnt<=wait_cnt+1'b1;
 end else begin
 wait_cnt<=8'd0;
 end
 end
//ADDRESS CHECKING ADDED FOR ADDITIONAL ERROR DETECTION(that is there was no special need for this except that now we can also detect
                                                  //     what is the cause for the given wrong address )
 always@(*)begin
 addr_ok_rd=0;
 addr_ok_wr=0;
 if(!misaligned) begin
   case(paddr) 
                GPIO_DIR, GPIO_OUT,
                INT_EN, INT_TYPE, INT_POL, INT_STATUS: begin
                    addr_ok_rd = 1'b1;// read write both
                    addr_ok_wr = 1'b1;
                end
                GPIO_IN, ID_REG: begin
                    addr_ok_rd = 1'b1;   // read-only
                    addr_ok_wr = 1'b0;
                end
					 GPIO_SET, GPIO_CLR, GPIO_TGL:begin
					     addr_ok_rd = 1'b0;   // write-only
                    addr_ok_wr = 1'b1;
					 end
   endcase
 end
 end
 
  assign pslverr=transfer_complete && (pwrite ? !addr_ok_wr : !addr_ok_rd);
  wire wr_en;
  assign wr_en=transfer_complete&&pwrite&&!pslverr&&pstrb[0];
  
//GPIO INPUTS 2-FLOPS SYNCHRONISATION
 
 always@(posedge pclk or negedge presetn)begin
 if(!presetn)begin
 reg_gpio_in<=8'd0;
 reg_gpio_sync<=8'd0;
 reg_gpio_prev<=8'd0;
 end else begin
 reg_gpio_in<=gpio_in;
 reg_gpio_sync<=reg_gpio_in;
 reg_gpio_prev<=reg_gpio_sync;
 end
 end
  
//INTERRUPT HANDLING
 
 wire [7:0]rise_edge,fall_edge,level_active,edge_active;
 assign rise_edge=~reg_gpio_prev&reg_gpio_sync;

 assign fall_edge=reg_gpio_prev&~reg_gpio_sync;

 assign level_active=(int_pol_reg&reg_gpio_sync)|(~int_pol_reg&~reg_gpio_sync);
 assign edge_active=(int_pol_reg&rise_edge)|(~int_pol_reg&fall_edge);
 
 wire [7:0] edge_set_mask = edge_active & int_type_reg;
 wire [7:0] edge_clr_mask = (wr_en && (paddr== INT_STATUS)) ? pwdata[7:0] : 8'h00;

    // Edge bits come from the latch, level bits follow the pin
 reg [7:0]int_edge_pending;
 wire [7:0] int_status = (int_type_reg & int_edge_pending) |
                            (~int_type_reg & level_active);

 assign irq = |(int_status & int_en_reg);

//REGISTER WRITES

 always@(posedge pclk or negedge presetn)begin
 if(!presetn)begin
 gpio_dir_reg<=8'd0;
 gpio_out_reg<=8'd0;
 int_en_reg<=8'd0;
 int_pol_reg<=8'd0;
 int_type_reg<=8'd0;

 end else if(wr_en &&!misaligned)begin

 case(paddr)

 GPIO_DIR:gpio_dir_reg<=pwdata[7:0];
 GPIO_OUT: gpio_out_reg <=pwdata[7:0];
 GPIO_SET: gpio_out_reg <= gpio_out_reg | pwdata[7:0];
 GPIO_CLR: gpio_out_reg <= gpio_out_reg & ~pwdata[7:0];
 GPIO_TGL: gpio_out_reg <= gpio_out_reg ^  pwdata[7:0];
 INT_EN:   int_en_reg   <=pwdata[7:0];
 INT_TYPE: int_type_reg <= pwdata[7:0];
 INT_POL:  int_pol_reg  <=pwdata[7:0];

 endcase
 end

 end  
 
 //INT EDGE PENDING
always@(posedge pclk or negedge presetn)begin
 if (!presetn)
        int_edge_pending <= 8'd0;
    else
        int_edge_pending <= (int_edge_pending & ~edge_clr_mask) | edge_set_mask;
end

 
//READS

 always@(*)begin
 if(!pwrite && !misaligned && apb_access)begin
 case(paddr)
 GPIO_DIR:prdata={24'd0,gpio_dir_reg};
 GPIO_OUT:prdata={24'd0,gpio_out_reg};
 GPIO_IN: prdata = {24'd0, reg_gpio_sync};
 INT_EN:prdata={24'd0,int_en_reg};
 INT_TYPE:prdata={24'd0,int_type_reg};
 INT_POL:prdata={24'd0,int_pol_reg};
 INT_STATUS:prdata={24'd0,int_status};
 ID_REG:prdata=ID_VALUE;
 default:prdata=32'd0;
 endcase

end else begin
prdata=32'd0;
end
end

assign gpio_oe=gpio_dir_reg;
assign gpio_out=gpio_out_reg;

endmodule
 
