# patch_copy.rb - fixes the stream bug in COPY. (1975-09-20, 36428 bytes) on a disk image
#   usage: ruby patch_copy.rb DISK.dsk      (close the emulator first; DISK.dsk is modified in place)
#
# The bug: COPY's word and byte stream routines (Gets / GetByte / Puts / PutByte) decrement the remaining
#   count first and, if it goes negative, switch to the next page before transferring. Switching resets the
#   count for the new page, but the current word (byte) is not subtracted again. After a switch during a word
#   read the count is 2 bytes too high, and at the next page boundary one word is read past the buffer
#   (the directory is misread: "Past Eof" -> Swat). Which page switches depends on the directory layout,
#   so it fails on some disks and not on others.
# The fix: in each of the four routines, after the switch, jump back to the start of the routine (where the
#   count is decremented) and redo it. A redundant LDA just before (re-reading the same value) is removed to
#   free one word for the JMP.
# (The Ruby version of patch_copy.py; it writes the same bytes.)
require_relative "altofs"

module PatchCopy
  BASE = 0o25214 - 7737                  # address - word position in the file
  SITES = [[0o41660, 0o41645],           # GetByte
           [0o41734, 0o41721],           # PutByte
           [0o42023, 0o42010],           # Gets
           [0o42116, 0o42103]].freeze    # Puts

  def self.jmp(frm, to)
    d = to - frm
    raise ArgumentError, "jump too far" unless d >= -128 && d <= 127
    0o000400 | (d & 0xFF)
  end

  def self.patch(words)
    SITES.each do |k, r|
      i = k - BASE
      abort "COPY. is already patched" if words[i - 1] == 0o100512 && words[i] == jmp(k, k + 9)
      unless words[i] == 0o100512 && (words[i - 1] & 0o177400) == 0o021000 && words[i + 1] == 0o000410
        abort format("COPY. does not contain the expected code (at %o)", k)
      end
      path = words[i + 2, 7]
      words[i - 1] = 0o100512            # NEGL# 0,0,SZC
      words[i] = jmp(k, k + 9)           # the ordinary path
      words[i + 1, 7] = path             # the call that switches pages (moved one word)
      words[i + 8] = jmp(k + 8, r)       # after switching, start the routine again
    end
    words
  end
end

if $PROGRAM_NAME == __FILE__
  abort "usage: ruby patch_copy.rb DISK.dsk" unless ARGV[0]
  d = AltoFS::Disk.new(ARGV[0])
  e = d.find("COPY") or abort "COPY. not found on the disk"
  b = d.read(e[:leader])
  abort "COPY. has an unexpected size (#{b.bytesize} bytes)" unless b.bytesize == 36428
  n = b.bytesize / 2
  w = PatchCopy.patch(b.unpack("n#{n}"))
  d.write_pages(d.chain(e[:leader])[1..], w.pack("n*") + b.byteslice(n * 2..))
  d.save
  puts "Patched COPY."
end
