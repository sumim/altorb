# alto_autotype.rb - the work of autotype.rb as a function, so that other programs (the Spinel setup,
#   spinel/setupspin.rb) can type into the Alto without starting autotype as another program.
#   AutoType.run(DISK, OUT, STEPS) does what "autotype DISK OUT STEP..." does (see autotype.rb for the
#   steps) and returns "" when it wrote OUT, or the message of what went wrong.
#   Written in the subset of Ruby that Spinel compiles (as autotype.rb was).
require_relative "alto"
require_relative "core_state"
require_relative "alto_typist"

module AutoType
  # "\r", "\n" and "\e" (ESC) written as two characters in a step -> the characters themselves
  #: (String) -> String
  def self.unescape(s)
    out = String.new
    i = 0
    while i < s.size
      c = s[i].to_s
      if c == "\\" && i + 1 < s.size
        n = s[i + 1].to_s
        if n == "r"
          out << "\r"; i += 2; next
        elsif n == "n"
          out << "\n"; i += 2; next
        elsif n == "e"
          out << "\e"; i += 2; next
        end
      end
      out << c
      i += 1
    end
    out
  end

  # Is there a file NAME (an Alto file name, case ignored) on the disk? Looks for its leader page:
  #   a sector whose label says page 0 of a file in use, with the name in the leader (BCPL string at word 6)
  #: (DiabloImage, String) -> bool
  def self.file_on_disk?(disk, name)
    want = (name.end_with?(".") ? name : name + ".").downcase
    v = 0
    while v < disk.nsectors
      sec = disk.sector(v)
      lab = sec[1]
      if lab[4].to_i == 0 && lab[0].to_i != 0xFFFF && lab[7].to_i != 0xFFFF
        data = sec[2]
        len = data[6].to_i >> 8
        if len == want.size
          got = String.new
          k = 0
          while k < len
            b = k + 1                                  # byte k+1 of the leader, from word 6
            w = data[6 + b / 2].to_i
            ch = b.even? ? (w >> 8) : (w & 0xFF)
            got << ch.chr
            k += 1
          end
          return true if got.downcase == want
        end
      end
      v += 1
    end
    false
  end

  # type STEPS into DISK (or into the Alto of a state file DISK.state, from that moment) and save the disk as OUT (or, when OUT ends in .state, the whole Alto as a state file
  # OUT with its disk OUT.dsk, as F12 of altorb.rb saves it). A first step "!xm@0" makes the Alto an
  # Alto II XM even when the disk does not ask for it. "" when done, otherwise what went wrong
  #: (String, String, Array[String]) -> String
  def self.run(disk_path, out_path, steps)
    return "Disk image not found: #{disk_path}" unless File.exist?(disk_path)
    return "#{out_path} already exists (it is never overwritten)" if File.exist?(out_path)
    state = out_path.end_with?(".state")
    return "#{out_path}.dsk already exists (it is never overwritten)" if state && File.exist?(out_path + ".dsk")
    from_state = disk_path.end_with?(".state")      # a state file (with its .state.dsk): go on from that moment
    return "State file's disk not found: #{disk_path}.dsk" if from_state && !File.exist?(disk_path + ".dsk")
    a = from_state ? Alto.from_core(disk_path) : Alto.new(DiabloImage.new(disk_path))
    if !steps.empty? && steps[0].to_s == "!xm@0"
      a.enable_xm
      steps = steps[1, steps.size - 1] || []
    end
    a.enable_xm if a.disk.wants_xm? && !a.xm?
    ty = Typist.new(a)
    a.boot unless from_state
    t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # run at least MIN fields, then until typing is done and the display (DASTART, 420) has been on 300 fields
    idle = lambda do |min|
      target = a.fields + min
      stable = 0
      cap = a.fields + 60_000
      while !(a.fields >= target && ty.idle? && stable >= 300) && a.fields <= cap
        f0 = a.fields
        a.run(50_000)
        stable = a.mem[0o420].to_i != 0 ? stable + (a.fields - f0) : 0
      end
      a.fields <= cap
    end

    report = lambda do |n, what|
      el = Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0
      puts "#{n.to_s.rjust(2, "0")} #{what.ljust(44)} field #{a.fields.to_s.ljust(7)} #{el.round(1)}s"
      $stdout.flush
    end

    ok = idle.call(300)
    report.call(1, "(boot)")
    n = 1
    si = 0
    while si < steps.size                     # (a while loop, not each: return from inside a block)
      s = steps[si].to_s
      si += 1
      n += 1
      at = s.rindex("@")
      return "step without @N: #{s}" if at.nil?
      text = AutoType.unescape(s[0, at].to_s)
      min = s[at + 1, s.size - at - 1].to_s.to_i
      if text.start_with?("!mouse ") || text.start_with?("!buttons ")
        w = text.split(" ")
        if w[0] == "!mouse"
          a.mouse_to(w[1].to_s.to_i, w[2].to_s.to_i)
        else
          a.mouse_buttons = w[1].to_s.to_i
        end
        ok = idle.call(min)
        report.call(n, text)
      elsif text.start_with?("!poke ")            # !poke ADDR OLD NEW (octal): a word of memory, only if it holds OLD
        w = text.split(" ")
        addr = w[1].to_s.to_i(8)
        old = w[2].to_s.to_i(8)
        return "#{text}: the word is #{a.rd(addr).to_s(8)}, not #{w[2]}" unless a.rd(addr) == old
        a.wr(addr, w[3].to_s.to_i(8))
        report.call(n, text)
      elsif text.start_with?("?")
        name = text[1, text.size - 1].to_s
        cap = a.fields + 400_000
        until AutoType.file_on_disk?(a.disk, name) || a.fields > cap
          f1 = a.fields + 2000
          a.run(50_000) while a.fields < f1
        end
        return "gave up waiting for #{name}" if a.fields > cap
        ok = idle.call(min)
        report.call(n, "(until #{name})")
      else
        ty.type(text) unless text.empty?
        ok = idle.call(min)
        report.call(n, text.empty? ? "(wait)" : text.strip[0, 44].to_s)
      end
      puts "   (display off for too long)" unless ok
    end
    if state
      a.save_core(out_path)
    else
      a.disk.save(out_path)
    end
    puts "Wrote #{out_path}"
    ""
  end
end
