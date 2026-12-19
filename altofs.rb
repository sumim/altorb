# altofs.rb - a small Alto file system tool for ContrAlto Diablo disk images (.dsk / .dsk44)
#
#   ruby altofs.rb IMAGE ls
#   ruby altofs.rb IMAGE df
#   ruby altofs.rb IMAGE get NAME [OUT|DIR]       OUT may be a file or a folder (existing, or ending in /)
#   ruby altofs.rb IMAGE put LOCALFILE [ALTONAME]
#   ruby altofs.rb IMAGE rm NAME
#   ruby altofs.rb IMAGE mv OLDNAME NEWNAME
#   ruby altofs.rb IMAGE to44 OUT.dsk44            the same pack as a Diablo 44 (twice the space)
#   ruby altofs.rb IMAGE inplace LOCALFILE NAME    rewrite a file of the same size without moving its pages
#   ruby altofs.rb IMAGE same NAME1 NAME2          compare two files on the disk
#
# Image: sectors of 267 little-endian words = pad(1) header(2) label(8) data(256).
#
# Free-page bookkeeping: a page is marked used/free in every allocation map the disk has:
#   - DiskDescriptor.  (later OS: 16-word header, freePages at [9], bit table from word 16)
#   - sys.stat.        (1975-era OS, e.g. animation.dsk: bit table from word 0, bit for VDA v at
#                       word v/16 MSB-first; the last two words are the last serial number (hi, lo).
#                       The Executive banner "NNN Pages" = number of 0 bits in the bit table words.)
# Labels are authoritative for "is this page free" (file id 177777 177777 177777).
#
# File times written by put are the current time, or SOURCE_DATE_EPOCH (seconds since 1970) when it is
# set, so that the same inputs give the same image.
#
# This is the Ruby version of altofs.py (removed); for the same inputs it writes the same bytes.

module AltoFS
  SEC = 534
  SECW = 267
  FREE = 0o177777
  SYSDIR_LEADER = 1

  class Error < StandardError; end

  class Disk
    attr_reader :s, :fn

    def initialize(fn)
      @fn = fn
      d = File.binread(fn)
      raise Error, "#{fn}: not a disk image (size #{d.size})" if d.empty? || d.size % SEC != 0
      @s = d.unpack("v*").each_slice(SECW).to_a
    end

    def bytes = @s.flatten.pack("v*")

    def save(fn = nil)
      File.binwrite(fn || @fn, bytes)
    end

    # addresses
    def self.r2v(r) = (((r >> 3) & 0o777) * 2 + ((r >> 2) & 1)) * 12 + ((r >> 12) & 0o17)
    def self.v2r(v) = (t = v / 12; ((v % 12) << 12) | ((t / 2) << 3) | ((t % 2) << 2))
    def r2v(r) = Disk.r2v(r)
    def v2r(v) = Disk.v2r(v)

    def label(v) = @s[v][3, 8]
    def setlabel(v, l) = (@s[v][3, 8] = l)
    def data(v) = @s[v][11, 256]

    def setdata(v, w)
      raise Error, "page data must be 256 words" unless w.size == 256
      @s[v][11, 256] = w
    end

    def nsectors = @s.size
    def labelfree(v) = label(v)[5, 3] == [FREE] * 3

    # files
    def chain(leader)
      out = []
      v = leader
      loop do
        out << v
        n = label(v)[0]
        return out if n == 0
        v = r2v(n)
      end
    end

    def read(leader)
      b = String.new(encoding: Encoding::BINARY)
      chain(leader)[1..].each { |v| b << data(v).pack("n*")[0, label(v)[3]] }
      b
    end

    # rewrite data pages of an existing chain in place (used for SysDir and the maps)
    def write_pages(vdas, payload)
      vdas.each_with_index do |v, i|
        chunk = payload.byteslice(i * 512, 512)
        break if chunk.nil? || chunk.empty?
        setdata(v, chunk.ljust(512, "\0".b).unpack("n*"))
      end
    end

    # directory
    def sysdir_words
      b = read(SYSDIR_LEADER)
      b.unpack("n#{b.size / 2}")
    end

    # make the file at least nbytes long, adding pages at the end if needed
    def grow_file(leader, nbytes)
      ch = chain(leader)
      dat = ch[1..]
      need = nbytes / 512 + 1                       # a full last page is followed by an empty one
      sn = label(leader)[5, 3]
      ms = maps
      if need > dat.size
        free = (1...nsectors).select { |v| labelfree(v) && ms.all? { |m| mapbit(m, v) == 0 } }
        raise Error, "disk full" if free.size < need - dat.size
        dat += free[0, need - dat.size]
      end
      allp = [leader] + dat
      (1...allp.size).each do |p|
        v = allp[p]
        nxt = p + 1 < allp.size ? v2r(allp[p + 1]) : 0
        prv = v2r(allp[p - 1])
        nchars = p < allp.size - 1 ? 512 : nbytes - 512 * (allp.size - 2)
        setdata(v, [0] * 256) unless ch.include?(v)
        setlabel(v, [nxt, prv, 0, nchars, p] + sn)
        ms.each { |m| setmapbit(m, v, true) }
      end
      l = data(leader)
      last = allp[-1]
      l[253, 3] = [last, allp.size - 1, label(last)[3]]
      setdata(leader, l)
      put_maps(ms)
    end

    def put_sysdir(words)
      write_pages(chain(SYSDIR_LEADER)[1..], words.pack("n*"))
    end

    def entries
      w = sysdir_words
      i = 0
      out = []
      while i < w.size
        typ = w[i] >> 10
        ln = w[i] & 0o1777
        break if ln == 0
        if typ == 1
          nb = w[i + 6, ln - 6].pack("n*")
          name = nb.byteslice(1, nb.getbyte(0)).force_encoding(Encoding::ISO_8859_1).encode(Encoding::UTF_8)
          out << { off: i, len: ln, sn: [w[i + 1], w[i + 2]], ver: w[i + 3], leader: w[i + 5], name: name }
        end
        i += ln
      end
      out
    end

    def find(name)
      name = name.end_with?(".") ? name : name + "."
      entries.find { |e| e[:name].downcase == name.downcase }
    end

    # allocation maps
    def file_words(name)
      e = find(name)
      return nil unless e
      pages = chain(e[:leader])[1..]
      b = read(e[:leader])
      [pages, b.unpack("n#{b.size / 2}")]
    end

    # list of maps: name, pages, words, base (bit-table start), sn (index of lastSn hi,lo), free (index or nil)
    def maps
      out = []
      r = file_words("DiskDescriptor")
      if r
        pages, w = r
        out << { name: "DiskDescriptor.", pages: pages, w: w, base: 16, sn: 4, free: 9 }
      end
      r = file_words("sys.stat")
      nwords = (@s.size + 15) / 16
      if r && r[1].size >= nwords + 2
        pages, w = r
        out << { name: "sys.stat.", pages: pages, w: w, base: 0, sn: w.size - 2, free: nil }
      end
      out
    end

    def mapbit(m, v) = (m[:w][m[:base] + v / 16] >> (15 - v % 16)) & 1

    def setmapbit(m, v, used)
      i = m[:base] + v / 16
      b = 1 << (15 - v % 16)
      w = m[:w]
      old = (w[i] >> (15 - v % 16)) & 1
      w[i] = used ? (w[i] | b) : (w[i] & ~b & 0xFFFF)
      w[m[:free]] = (w[m[:free]] + (used ? -1 : 1)) & 0xFFFF if m[:free] && old != (used ? 1 : 0)
    end

    # count only bits for pages that exist (the bit table is rounded up to whole words)
    def mapfree(m) = (0...nsectors).count { |v| mapbit(m, v) == 0 }

    def put_maps(ms)
      ms.each { |m| write_pages(m[:pages], m[:w].pack("n*")) }
    end

    # Diablo 31 -> Diablo 44. Disk addresses have the same form on both, so every existing sector keeps
    # its place; the new cylinders are added as free pages, and DiskDescriptor is rebuilt for the larger
    # pack from the labels (which also repairs a stale free-page count). DiskDescriptor grows by one page
    # (its bit table doubles). Returns the number of free pages.
    def to44
      n31 = @s.size
      raise Error, "not a Diablo 31 pack (#{n31} sectors)" unless n31 == 4872
      e = find("DiskDescriptor")
      raise Error, "no DiskDescriptor (an OS older than the one with DiskDescriptor?)" unless e
      (n31...2 * n31).each { |v| @s << ([0, 0, v2r(v)] + [0, 0, 0, 0, 0, FREE, FREE, FREE] + [0] * 256) }
      pages, w = file_words("DiskDescriptor")
      nbt = (@s.size + 15) / 16
      last = pages[-1]
      old = label(last)
      add = (((last + 1)...@s.size).to_a + (1...last).to_a).find { |v| labelfree(v) }
      nchars = (16 + nbt) * 2 - 512 * pages.size
      raise Error, "unexpected DiskDescriptor size" unless nchars > 0 && nchars <= 512
      setlabel(last, [v2r(add)] + old[1, 2] + [512] + old[4, 4])
      setlabel(add, [0, v2r(last), 0, nchars, old[4] + 1] + old[5, 3])
      pages += [add]
      hdr = w[0, 16]
      hdr[1] = 406
      hdr[7] = nbt
      bt = [0] * nbt
      @s.size.times { |v| bt[v / 16] |= 1 << (15 - v % 16) unless labelfree(v) }
      (@s.size...nbt * 16).each { |v| bt[v / 16] |= 1 << (15 - v % 16) }   # past the end: mark used
      hdr[9] = (0...@s.size).count { |v| labelfree(v) }
      write_pages(pages, (hdr + bt).pack("n*"))
      ld = data(e[:leader])
      if ld[253] == v2r(last) || ld[253] == last
        ld[253] = ld[253] == v2r(last) ? v2r(add) : add
        ld[254] = pages.size
        ld[255] = nchars
        setdata(e[:leader], ld)
      end
      hdr[9]
    end

    def next_sn(ms)
      cur = 0
      ms.each { |m| cur = [cur, (m[:w][m[:sn]] << 16) | m[:w][m[:sn] + 1]].max }
      entries.each { |e| cur = [cur, ((e[:sn][0] & 0o17777) << 16) | e[:sn][1]].max }
      cur += 1
      ms.each { |m| m[:w][m[:sn]] = cur >> 16; m[:w][m[:sn] + 1] = cur & 0xFFFF }
      [cur >> 16, cur & 0xFFFF]
    end

    # operations
    def rm(name)
      e = find(name)
      return false unless e
      ms = maps
      chain(e[:leader]).each do |v|
        l = label(v)                                # same label form the Alto OS writes when it deletes
        l[0] = l[1] = 0
        l[5] = l[6] = l[7] = FREE
        setlabel(v, l)
        ms.each { |m| setmapbit(m, v, false) }
      end
      put_maps(ms)
      w = sysdir_words
      w[e[:off]] = e[:len]                          # type 0 = free hole
      put_sysdir(w)
      true
    end

    def self.alto_time
      t = ENV["SOURCE_DATE_EPOCH"] ? ENV["SOURCE_DATE_EPOCH"].to_i : Time.now.to_i
      (t + 2_117_503_696) & 0xFFFFFFFF              # seconds 1901-01-01 .. 1970-01-01
    end

    def name_words(name, pad_to = nil)
      nb = [name.size].pack("C") + name.encode(Encoding::ISO_8859_1).b
      nb = pad_to ? nb.ljust(pad_to, "\0".b) : (nb.size.odd? ? nb + "\0".b : nb)
      nb.unpack("n*")
    end

    # put the directory entry ent into SysDir: the first hole that fits, or at the end
    def insert_entry(ent)
      w = sysdir_words
      i = 0
      placed = false
      while i < w.size
        typ = w[i] >> 10
        ln = w[i] & 0o1777
        break if ln == 0
        if typ == 0 && (ln == ent.size || ln >= ent.size + 1)
          rest = ln - ent.size
          w[i, ent.size] = ent
          w[i + ent.size] = rest if rest > 0
          placed = true
          break
        end
        i += ln
      end
      unless placed                                 # no hole big enough: append and lengthen SysDir
        w = w[0, i] + ent
        grow_file(SYSDIR_LEADER, w.size * 2)
      end
      put_sysdir(w)
    end

    def put_bytes(payload, name)
      name = name.end_with?(".") ? name : name + "."
      payload = payload.b
      rm(name)
      ms = maps
      npages = 1 + [1, (payload.bytesize + 511) / 512].max
      # Alto convention: the last page is never full (a full last page is followed by an empty one)
      npages += 1 if payload.bytesize > 0 && payload.bytesize % 512 == 0
      free = (1...nsectors).select { |v| labelfree(v) && ms.all? { |m| mapbit(m, v) == 0 } }
      free = (1...nsectors).select { |v| labelfree(v) } if free.size < npages   # maps may be stale
      raise Error, "disk full" if free.size < npages
      vs = free[0, npages]
      sn1, sn2 = next_sn(ms)
      ver = 1
      now = Disk.alto_time
      vs.each_with_index do |v, p|
        nxt = p + 1 < vs.size ? v2r(vs[p + 1]) : 0
        prv = p > 0 ? v2r(vs[p - 1]) : 0
        if p == 0
          nchars = 512
        else
          chunk = payload.byteslice((p - 1) * 512, 512) || "".b
          nchars = chunk.bytesize
          setdata(v, chunk.ljust(512, "\0".b).unpack("n*"))
        end
        setlabel(v, [nxt, prv, 0, nchars, p, ver, sn1, sn2])
        ms.each { |m| setmapbit(m, v, true) }
      end
      l = [0] * 256                                 # leader page
      l[0, 6] = [now >> 16, now & 0xFFFF] * 3
      l[6, 20] = name_words(name, 40)
      l[246] = (26 << 8) | 210
      l[248, 5] = [0o100000, 0o144, 1, 0, SYSDIR_LEADER]
      last = vs[-1]
      l[253, 3] = [last, vs.size - 1, label(last)[3]]
      setdata(vs[0], l)
      put_maps(ms)
      ent = [0, sn1, sn2, ver, 0, vs[0]] + name_words(name)
      ent[0] = (1 << 10) | ent.size
      insert_entry(ent)
      vs
    end

    def put(local, name) = put_bytes(File.binread(local), name)

    # rename a file: the directory entry and the name in the leader page; the pages stay where they are
    def mv(old, new)
      new = new.end_with?(".") ? new : new + "."
      e = find(old)
      raise Error, "not found: #{old}" unless e
      raise Error, "already exists: #{new}" if find(new) && find(new)[:leader] != e[:leader]
      raise Error, "name too long: #{new}" if new.size > 39
      w = sysdir_words
      ent = w[e[:off], 6] + name_words(new)
      ent[0] = (1 << 10) | ent.size
      if ent.size == e[:len]
        w[e[:off], ent.size] = ent
        put_sysdir(w)
      else
        w[e[:off]] = e[:len]                        # old entry becomes a hole
        put_sysdir(w)
        insert_entry(ent)
      end
      l = data(e[:leader])
      l[6, 20] = name_words(new, 40)
      setdata(e[:leader], l)
      true
    end
  end
end

if $PROGRAM_NAME == __FILE__
  img, cmd, *args = ARGV
  usage = "usage: ruby altofs.rb IMAGE ls | df | get NAME [OUT|DIR] | put LOCALFILE [ALTONAME] | rm NAME | " \
          "mv OLD NEW | to44 OUT.dsk44 | inplace LOCALFILE NAME | same NAME1 NAME2"
  abort usage unless img && cmd
  begin
    d = AltoFS::Disk.new(img)
    case cmd
    when "ls"
      d.entries.each do |e|
        printf("%-24s sn=%o,%o leader=%d bytes=%d\n", e[:name], e[:sn][0], e[:sn][1], e[:leader], d.read(e[:leader]).bytesize)
      end
    when "get"
      e = d.find(args[0].to_s) or abort "not found: #{args[0]}"
      base = e[:name].chomp(".")
      out = args[1] || base
      if File.directory?(out) || out.end_with?("/", "\\")
        Dir.mkdir(out) unless File.directory?(out)
        out = File.join(out, base)
      else
        parent = File.dirname(out)
        abort "no such directory: #{parent}" unless File.directory?(parent)
      end
      File.binwrite(out, d.read(e[:leader]))
      puts out
    when "put"
      vs = d.put(args[0], args[1] || File.basename(args[0]))
      d.save
      puts "pages #{vs.inspect}"
    when "rm"
      puts d.rm(args[0]) ? "True" : "False"
      d.save
    when "mv"
      d.mv(args[0], args[1])
      d.save
      puts "#{args[0]} -> #{args[1]}"
    when "to44"
      free = d.to44
      d.save(args[0])
      puts "#{args[0]}: Diablo 44, #{free} free pages"
    when "df"
      puts "free by labels: #{(0...d.nsectors).count { |v| d.labelfree(v) }}"
      d.maps.each do |m|
        extra = m[:free] ? " (header freePages=#{m[:w][m[:free]]})" : ""
        printf("free in %-16s %d%s\n", m[:name] + ":", d.mapfree(m), extra)
      end
    when "inplace"
      e = d.find(args[1].to_s) or abort "not found: #{args[1]}"
      payload = File.binread(args[0])
      old = d.read(e[:leader])
      abort "size differs: #{payload.bytesize} (local) vs #{old.bytesize} (disk)" if payload.bytesize != old.bytesize
      d.write_pages(d.chain(e[:leader])[1..], payload)
      d.save
      puts "rewrote #{e[:name]}"
    when "same"
      a = d.read(d.find(args[0])[:leader])
      b = d.read(d.find(args[1])[:leader])
      if a == b
        puts "same"
      else
        diff = a.bytes.zip(b.bytes).count { |x, y| x != y } + (a.bytesize - b.bytesize).abs
        puts "DIFFERENT (#{diff} of #{[a.bytesize, b.bytesize].max} bytes)"
      end
    else
      abort usage
    end
  rescue AltoFS::Error, SystemCallError => e
    abort "Error: #{e.message}"
  end
end
