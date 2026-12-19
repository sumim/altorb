module Disasm
  FN = %w[COM NEG MOV INC ADC SUB ADD AND]; SH = ["", "L", "R", "S"]; CY = ["", "Z", "O", "C"]
  SK = ["", "SKP", "SZC", "SNC", "SZR", "SNR", "SEZ", "SBN"]
  NP = %w[DIR EIR BRI RCLK SIO BLT BLKS SIT JMPRAM RDRAM WRTRAM DIRS VERS DREAD DWRITE DEXCH MUL DIV DIAG1 DIAG2 BITBLT]
  def self.sx(d) = d >= 0x80 ? d - 0x100 : d
  def self.addr(ir, a)
    d = ir & 0xFF; ind = (ir & 0x400) != 0 ? "@" : ""
    case (ir >> 8) & 3
    when 0 then "#{ind}#{d.to_s(8)}"
    when 1 then "#{ind}.#{format('%+d', sx(d))} (#{((a + sx(d)) & 0xFFFF).to_s(8)})"
    when 2 then "#{ind}#{sx(d).to_s(8)},2"
    else "#{ind}#{sx(d).to_s(8)},3"
    end
  end
  def self.dis(ir, a)
    if ir >= 0x8000
      "#{FN[(ir >> 8) & 7]}#{CY[(ir >> 4) & 3]}#{SH[(ir >> 6) & 3]}#{(ir & 8) != 0 ? '#' : ''} #{(ir >> 13) & 3},#{(ir >> 11) & 3}#{(ir & 7) != 0 ? ',' + SK[ir & 7] : ''}"
    else
      case ir >> 13
      when 0 then "#{%w[JMP JSR ISZ DSZ][ir >> 11]} #{addr(ir, a)}"
      when 1 then "LDA #{(ir >> 11) & 3},#{addr(ir, a)}"
      when 2 then "STA #{(ir >> 11) & 3},#{addr(ir, a)}"
      else
        case ir & 0xFF00
        when 0x6000 then "CYCLE #{ir & 15}"
        when 0x6200 then NP[ir & 0xFF] || "NOPAR?#{(ir & 0xFF).to_s(8)}"
        when 0x6900 then "JSRII .#{format('%+d', sx(ir & 0xFF))} (#{((a + sx(ir & 0xFF)) & 0xFFFF).to_s(8)})"
        when 0x6A00 then "JSRIS #{sx(ir & 0xFF).to_s(8)},2"
        when 0x6E00 then "CONVERT #{sx(ir & 0xFF).to_s(8)}"
        else "TRAP #{ir.to_s(8)}"
        end
      end
    end
  end
  def self.listing(mem, from, n)
    (from...(from + n)).map { |a| format("%06o: %06o  %s", a, mem[a], dis(mem[a], a)) }
  end
end
