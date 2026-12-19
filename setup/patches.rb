# patches.rb - the changes setup.rb makes to a copy of animation.dsk (Ruby versions of patch_vmem.py
#   and the clean-up of animation_dsk_patch.py; for the same disk they write the same bytes)
require "digest"
require_relative "../altofs"

module Patches
  class Error < StandardError; end

  def self.require!(cond, msg)
    raise Error, msg unless cond
  end

  # Replace a file's bytes without touching labels or unused page bytes (same length only).
  def self.write_changed(disk, leader, old, new)
    require!(old.bytesize == new.bytesize && old.bytesize.even?, "unexpected file length")
    offset = 0
    disk.chain(leader)[1..].each do |v|
      n = disk.label(v)[3]
      require!(n.even? && n >= 0 && n <= 512, "unexpected page length")
      (0...n).step(2) do |i|
        a = offset + i
        disk.s[v][11 + i / 2] = new.byteslice(a, 2).unpack1("n") if old.byteslice(a, 2) != new.byteslice(a, 2)
      end
      offset += n
    end
    require!(offset == new.bytesize && disk.read(leader) == new, "read-back verification failed")
  end

  # ---- adisp.sr: the source of ADISP in the animation SMALLTALK ----
  # setup/adisp-fix.diff is a unified diff over the CR-separated lines of the Alto file; it carries the
  # sha256 of the file before and after. setup then builds the animation SMALLTALK from the sources
  # with ABUILD.CM, so the executable agrees with its sources.
  def self.apply_diff(old, diff_text)
    before = diff_text[/^# sha256 of adisp.sr before: (\h{64})/, 1]
    after = diff_text[/^# sha256 after: +(\h{64})/, 1]
    require!(before && after, "adisp-fix.diff has no sha256 lines")
    return old if Digest::SHA256.hexdigest(old) == after
    require!(Digest::SHA256.hexdigest(old) == before, "adisp.sr is not the original one adisp-fix.diff is for")
    src = old.b.split("\r", -1)
    out = []
    pos = 0                                       # next line of src not yet copied
    hunk = nil
    diff_text.b.each_line(chomp: true) do |l|
      next if l.start_with?("#", "---", "+++")
      if (m = l.match(/\A@@ -(\d+)(?:,\d+)? \+\d+(?:,\d+)? @@/))
        start = m[1].to_i - 1
        require!(start >= pos, "adisp-fix.diff: hunks out of order")
        out.concat(src[pos...start]); pos = start
        hunk = true
      elsif hunk && (l.start_with?(" ") || l.start_with?("-"))
        require!(src[pos] == l[1..], "adisp-fix.diff does not match adisp.sr at line #{pos + 1}")
        out << src[pos] if l.start_with?(" ")
        pos += 1
      elsif hunk && l.start_with?("+")
        out << l[1..]
      elsif !l.empty?
        require!(false, "adisp-fix.diff: unexpected line #{l[0, 20].inspect}")
      end
    end
    out.concat(src[pos..])
    new = out.join("\r")
    require!(Digest::SHA256.hexdigest(new) == after, "adisp.sr after adisp-fix.diff is not the expected one")
    new
  end

  # ---- build command files that skip what is already there ----
  # BUILD.CM and ABUILD.CM without their DELETE lines and without the ASM lines whose .BR is on the disk.
  # setup removes SMALLTALK. (.BS, .BM) itself first, and keeps only .BR files known to be the same
  # bytes as ASM makes them now (SHIPPED_BR below, and those of a build made earlier in the same run).
  def self.quick_cm(cm, disk)
    lines = cm.b.split("\r").reject { |l| l.strip.empty? || l.start_with?("DELETE") }
    skipped = 0
    lines = lines.reject do |l|
      next false unless l.start_with?("ASM")
      br = l.split[1].sub(/\.(SR|16)\z/i, "") + ".BR"
      disk.find(br) ? (skipped += 1; true) : false
    end
    require!(lines.last.to_s.start_with?("BLDR"), "unexpected command file")
    [lines.join("\r") + "\r", lines.count { |l| l.start_with?("ASM") }, skipped]
  end

  # .BR files on animation.dsk that are byte for byte what ASM makes from the sources on the same disk
  # (BUILD.CM, and ABUILD.CM with adisp.sr after adisp-fix.diff). The others on animation.dsk differ in a
  # few bytes from what the sources give now, and are removed.
  SHIPPED_BR = {
    "AALTINIT.BR" => "340ac260fc3923214bf0a8267a7191c440d52de437b9ff96e3a6996983c7fd06",
    "ADOT.BR" => "ceb86b5e41b0f93faf2d0805156df12daa65cb723e3755fc2c8d4f8698cab3ef",
    "AINTR.BR" => "1d5e195e90c20fb3390947042523e3a61d4134150da23094c0f36d6e7f6a52dc",
    "AJSR.BR" => "58d6e9a4ebbd220b12fb7f8eed2e187fba7296fc8f64e74069e17407eccf1c17",
    "ALDCUR.BR" => "48d0a6a765d22677891d5739ae7e98dd475db96f6b8deeb721a49b72161cf7f6",
    "ALLOC.BR" => "f43ce805a9da537faf004d977e9825e2eadd28939b0bdc44076fdbd2d41c35a0",
    "ALTINIT.BR" => "7f9596bd46db7b61a49ad18de2c987a2bebb434a94bb38309c3ef44cf2b014b8",
    "AMISC.BR" => "2223dfbc5d9ac9204bef293208f8fff774674ca41209641c085a74c84a4d802b",
    "AOPEN.BR" => "f893fb43a9a037e03f6587c1c064d0ee83ce149c0a90350c60645c58b19598c5",
    "APAGE0.BR" => "189bac6eaecd78679ce293e04adbb1b80e68d272dd5c493c4c8412e23b2886f4",
    "APAGE1.BR" => "7d476bb2f8a1781afa22454f610ce333c3ec497ef5e26a1b09c46bf414b2e309",
    "APAK.BR" => "9b7992315a26264ec4fd2257c7a8c0caaba2a1cdde70e67010caacdf6927b2e9",
    "APAKEND.BR" => "692eaa04c233d8af7952610067f65986c9cdbe192c9a38353689a4e88e0f9b1a",
    "APASTE.BR" => "65ce94c322748c4987eefe1f3bcf41138be1750f83e16fa8d9013d2427fc941b",
    "ATRAPS.BR" => "3f3928a0aed96d3685c2184db70c067a775183bf9e279b68fa4104f3ee78c140",
    "BLAST.BR" => "2631d4da86aa2fe0ee7266f83a6c332cb65200c573a5b3041a67fe6b843a686f",
    "CODE.BR" => "178e02e076575f0a5e1f2ab55b70b4afc078092fbf16355b6ba85bebe769e9f9",
    "CODE2.BR" => "f02bf97c5b5742119e13e099cb4ef3033dc34b2ac5b64804ef0bffaf08b47c5f",
    "COMM.BR" => "faf7ce1e4fafc939bc68239f76667186b3dc011207760c723077bac076759bd9",
    "CRANK.BR" => "8281df333be285664d105bf1afa8b23150eb46482fcbb3f1e6bdce127df8bf80",
    "CRUTCH.BR" => "7a6a73189611e53b4e102485bee24df0690f18369d4eef98762524494fb91bdc",
    "EVAL.BR" => "99ad479d944cf3d98800e1852c6e6923b04351ca08980d7c6a4b77bf9906308a",
    "FLOAT.BR" => "ef9f93d13e2fbeb6dd847cd94d2afdcf745569453878163e53d1b4682917f788",
    "FPCLAS.BR" => "c7bd9479277c0a10806a22f6ddce8bfb5a32cffbdb9da97ef89ee486f58a2151",
    "FUNCS.BR" => "5ab9268582e134a6cec5f26f811b6a491adb49d4412faba1cc69998568b8bba8",
    "GCHAR.BR" => "3ae25dacaa3d766a9027103c7a9eafa3d17edb33655c1eb4482f5d338737a3ae",
    "INITALTOIO.BR" => "74ac6024b8cbb1df6d3f11c97fd19053d1d523492032461286b702f0570c7666",
    "LAST.BR" => "8fc3f6d1b3e120926074d9fc845a794147397547a3c91bc0ea301edfd89ac8ee",
    "MEM.BR" => "d876d97856dd7baac3f80e05945974b031b5652d9e6f2800076e075d6216a47f",
    "OUTINLD.BR" => "18dd55b3e0510fa834976c6f3c4821908c3431ca820aab67a96cfe254768470e",
    "PAGE0.BR" => "5fcd53856fc18db0f3c717824aa73b6ffc24689d3ea042081e1d204de4179a52",
    "PAGE1.BR" => "fad763c74f053f71d3ea0aec61516665de60808032b1743e7c556f1712df6068",
    "READ.BR" => "0e43ac91e153a37a619e3ff7db1ed7c8b29b2a2e6c34dca99c1051db69729475",
    "RSDNT.BR" => "94f7ce9a1da5a4c5e0db6e9cd0460a03799cb33fc18f916a20b85592ac632d16",
    "SMASYSCAT2.BR" => "9af44215fd0818f6bd56200ccac7a17b8475356a0552e52b6705f0c950dc3fe1",
    "SMDISPCAT1.BR" => "4e1148aff3afcf03bbf640fa9816741691646d80986c420b4eabf517634d065e",
    "SMDISPCAT2.BR" => "6f6f8ab605fb813e00a8a4c63708704a6d586fabaedcb97f64dd3e831d05f930",
    "SSCAN.BR" => "7c6e20292712f3eb0a450b50e8863e9514f6dd392d17cf972f850aebf1159b98",
    "SWATRES.BR" => "3e1b99c1a6516b8adee40e7339c9762ba974411a21fc8cd8b4d29682350d1c93",
    "TURTL.BR" => "671b8c34b05867f0dd2482bf6e667087f709dbe97a48b298a9eb3ebc241107d2",
    "UPDATETIMER.BR" => "eff9f01787c9d25479de400c87a1ae841a8691a02aabe86c11599291bb0a4afd",
  }.freeze

  # ---- AALLDEFS: ALLDEFS for the animation version ----
  # ALLDEFS without the editor (THE SMALLTALK EDITOR: edit, veced and its helpers), without classprint,
  # show and showev (the end of BOOTSTRAPPING REVISITED), and without fix (which calls veced). In the
  # narrow window of SHAZAM they scroll out of sight and are of no use; leaving them out gives about 2000
  # more words of memory than ALLDEFS. filout uses showev, so it does not work in SHAZAM either.
  ALLDEFS_SHA = "023dcd6062d782fdda707883cb917afd4e5e005ae75696d2325b8699fedaefd9"
  AALLDEFS_SHA = "74de45c2fd2d1027e44e97aa76a5d85b931d757280fdc9a622ad03236006b9d9"

  def self.aalldefs(alldefs)
    d = alldefs.b
    require!(Digest::SHA256.hexdigest(d) == ALLDEFS_SHA, "ALLDEFS is not the one on animation.dsk")
    fa = d.index("to fix vec")
    fb = d.index("^h60.^f0.'", fa) + "^h60.^f0.'\r\n".size
    ea = d.rindex("'", d.index("THE SMALLTALK EDITOR"))
    eb = d.rindex("'", d.index("*****Keyboard translation"))
    require!(fa < fb && fb < ea && ea < eb, "unexpected ALLDEFS")
    out = d[0...fa] + d[fb...ea] + d[eb..]
    require!(Digest::SHA256.hexdigest(out) == AALLDEFS_SHA, "AALLDEFS is not the expected one")
    out
  end

  # ---- VMEM. <- OVMEM. ----
  def self.vmem(disk)
    src = disk.find("OVMEM.")
    dst = disk.find("VMEM.")
    require!(src && dst, "both OVMEM. and VMEM. must exist")
    source = disk.read(src[:leader])
    old = disk.read(dst[:leader])
    require!(source.bytesize == 36864 && old.bytesize == source.bytesize, "unexpected VMEM./OVMEM. file size")
    sc = disk.chain(src[:leader])
    dc = disk.chain(dst[:leader])
    require!((sc & dc).empty?, "VMEM. and OVMEM. share disk pages")
    pages = dc[1..]
    lens = pages.map { |v| disk.label(v)[3] }
    require!(lens == [512] * 72 + [0] || lens == [512] * 72, "unexpected VMEM. page layout")
    return false if old == source
    disk.write_pages(pages, source)
    require!(disk.read(dst[:leader]) == source && disk.read(src[:leader]) == source, "read-back verification failed")
    true
  end

  # ---- build intermediates ----
  # The DELETE lines of BUILD.CM (plain SMALLTALK) and ABUILD.CM (animation SMALLTALK), without SMALLTALK.,
  # SMALLTALK.BS and SMALLTALK.BM (= BUILDCLEAN.CM and ABUILDCLEAN.CM). ASM remakes them from the .SR files.
  BUILD_DELETE = %w[
    FIRST.BR PAGE0.BR EVAL.BR GCHAR.BR FLOAT.BR FPCLAS.BR BLAST.BR COMM.BR
    OPEN.BR GTINS.BR SCAN.BR CKPAR.BR CLEAR.BR BLKMV.BR CLREM.BR SETXY.BR
    SETUP.BR DSPCH.BR LNOUT.BR BKSPC.BR SCROL.BR MAZUR.BR PSTRG.BR NEWLN.BR
    UPDAT.BR CLRWF.BR CKSTF.BR INSEC.BR DOMOD.BR FNDMS.BR SMFCODE.BR SMFILES.BR
    SMALLOC.BR SMLOOK.BR SMFSET.BR SMDSK.BR MEM.BR TURTL.BR ALTINIT.BR UPDATETIMER.BR
    LAST.BR CODE.BR CODE2.BR READ.BR SSCAN.BR FUNCS.BR PAGE1.BR CRUTCH.BR
    RSDNT.BR OUTINLD.BR SMSYSCAT1.BR SMDISPCAT1.BR SMDISPCAT2.BR SMFILECAT.BR SMSYSCAT2.BR
  ].freeze
  ABUILD_DELETE = %w[
    AFIRST.BR APAGE0.BR EVAL.BR GCHAR.BR FLOAT.BR FPCLAS.BR BLAST.BR ACOMM.BR
    AOPEN.BR GTINS.BR SCAN.BR CKPAR.BR CLEAR.BR BLKMV.BR CLREM.BR SETXY.BR
    SETUP.BR DSPCH.BR LNOUT.BR BKSPC.BR SCROL.BR MAZUR.BR PSTRG.BR NEWLN.BR
    UPDAT.BR CLRWF.BR CKSTF.BR INSEC.BR DOMOD.BR FNDMS.BR SMFCODE.BR SMFILES.BR
    SMALLOC.BR SMLOOK.BR SMFSET.BR SMDSK.BR AMISC.BR AUTIL.BR ADISP.BR AINTR.BR
    ALDCUR.BR AJSR.BR AEASEL.BR APASTE.BR APAK.BR ADOT.BR APAKEND.BR ATRAPS.BR
    MEM.BR TURTL.BR AALTINIT.BR UPDATETIMER.BR LAST.BR CODE.BR CODE2.BR READ.BR
    SSCAN.BR FUNCS.BR APAGE1.BR CRUTCH.BR RSDNT.BR OUTINLD.BR SMASYSCAT1.BR SMDISPCAT1.BR
    SMDISPCAT2.BR SMFILECAT.BR SMANIMCAT.BR SMASYSCAT2.BR
  ].freeze

  # delete the .BR files above that are on the disk; returns [files, pages freed]. With keep_shipped,
  # those listed in SHIPPED_BR with the same bytes stay.
  def self.remove_build_intermediates(disk, keep_shipped: false)
    files = pages = 0
    (BUILD_DELETE + ABUILD_DELETE).uniq.each do |n|
      e = disk.find(n)
      next unless e
      next if keep_shipped && SHIPPED_BR[n] == Digest::SHA256.hexdigest(disk.read(e[:leader]))
      pages += disk.chain(e[:leader]).size
      disk.rm(n)
      files += 1
    end
    [files, pages]
  end
end
