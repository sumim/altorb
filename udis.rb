# udis.rb — Alto のマイクロ命令（32 ビット）を読める形にする（Contralto2 の MicroInstruction に倣う）
#
#   Parts of this file are a Ruby translation of Contralto2 (https://github.com/jdersch/Contralto2):
#     Copyright (c) 2016-2020 Living Computers: Museum+Labs
#     Copyright (c) 2016-2024 Josh Dersch
#   used under the BSD 3-Clause License (the full text is in LICENSE).
module UDis
  ALUF = %w[BUS T BUS|T BUS&T BUS^T BUS+1 BUS-1 BUS+T BUS-T BUS-T-1 BUS+T+1 BUS+SKIP BUS.T BUS&~T ?16 ?17]
  BS = %w[R RLOAD NONE BS3 BS4 MD MOUSE DISP]
  F1 = %w[- MAR<- TASK BLOCK L<-LSH1 L<-RSH1 L<-LCY8 CONST]
  EF1 = { 8 => "SWMODE", 9 => "WRTRAM", 10 => "RDRAM", 11 => "RMR<-", 12 => "F1_14", 13 => "ESRB<-", 14 => "RSNF", 15 => "STARTF" }
  F2 = %w[- BUS=0 SH<0 SH=0 BUS ALUCY MD<- CONST]
  EF2 = { 8 => "BUSODD", 9 => "MAGIC", 10 => "DNS<-", 11 => "ACDEST", 12 => "IR<-", 13 => "IDISP", 14 => "ACSOURCE", 15 => "F2_17" }
  def self.fields(w)
    w ^= 0x00088400                    # 反転して格納されているビット（Contralto2 の MapRAMWord）
    { rsel: w >> 27, aluf: (w >> 23) & 15, bs: (w >> 20) & 7, f1: (w >> 16) & 15, f2: (w >> 12) & 15,
      t: (w >> 11) & 1, l: (w >> 10) & 1, nxt: w & 0o1777 }
  end
  def self.dis(w, emu: true)
    f = fields(w)
    parts = []
    parts << "R#{f[:rsel].to_s(8)}"
    parts << "BS=#{BS[f[:bs]]}" << "ALU=#{ALUF[f[:aluf]]}"
    parts << (f[:f1] < 8 ? F1[f[:f1]] : (emu ? EF1[f[:f1]] : "F1_#{f[:f1].to_s(8)}"))
    parts << (f[:f2] < 8 ? F2[f[:f2]] : (emu ? EF2[f[:f2]] : "F2_#{f[:f2].to_s(8)}"))
    parts << "T<-" if f[:t] == 1
    parts << "L<-" if f[:l] == 1
    parts << "NEXT=#{f[:nxt].to_s(8)}"
    parts.reject { |x| x == "-" }.join(" ")
  end
end
if __FILE__ == $0
  ram = File.binread(ARGV[0]).unpack("N*")
  a, b = (ARGV[1] || "0").to_i(8), (ARGV[2] || "1777").to_i(8)
  (a..b).each { |i| puts "%04o %011o  %s" % [i, ram[i], UDis.dis(ram[i])] }
end
