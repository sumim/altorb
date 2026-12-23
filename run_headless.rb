# run_headless.rb - runs the Alto without a window, for testing. Arguments in order: a number = run that many
#   instructions, xxx.png = save the screen, anything else = keystrokes (\r = RETURN, \n = LF)
#   e.g. ruby run_headless.rb st72sv.dsk 6000000 "12/08 1200\r" 6000000 exec.png
#   Nothing is written back to the disk
require_relative "alto"; require_relative "alto_kbd"; require_relative "alto_display"
disk = DiabloImage.new(ARGV[0])
a = Alto.new(disk); ty = AltoKbd::Typist.new(a)
a.enable_xm if ENV["XM"] || disk.wants_xm?                         # as altorb.rb decides (XM=1 forces it)
a.enable_three_k if ENV["THREEK"] || (a.xm? && disk.wants_three_k?)  # the 3K control RAM (Smalltalk-80)
a.on_field { ty.field }
a.boot
bm = AltoBitmap.new(Alto::DISP_W, Alto::DISP_H)
args = ARGV[1..]
i = 0
while i < args.size
  case args[i]
  when /\A\d+\z/
    n = args[i].to_i
    begin
      a.run(n)
    rescue Alto::Unimpl => e
      puts "UNIMPL #{e.message} at step #{a.steps}"; break
    end
  when /\.png\z/ then a.render(bm); bm.to_png(args[i]); puts "#{args[i]} @#{a.steps} pc=#{a.pc.to_s(8)}"
  else ty.type(args[i].gsub("\\r", "\r").gsub("\\n", "\n"))
  end
  i += 1
end
