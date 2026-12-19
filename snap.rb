# 状態を Marshal で保存・復元して、長い起動を何度もやり直さない
require_relative "alto"; require_relative "alto_kbd"; require_relative "alto_display"; require_relative "disasm"; require_relative "ucode"; require_relative "hle_anim"
def snap_save(a, path) = File.binwrite(path, Marshal.dump(a.instance_variables.reject { |v| v == :@on_field }.to_h { |v| [v, a.instance_variable_get(v)] }))
def snap_load(path, disk)
  h = Marshal.load(File.binread(path))
  a = Alto.allocate
  h.each { |k, v| a.instance_variable_set(k, v) }
  h[:@uc]&.alto = a          # マイクロコードの段の状態（あれば）を Alto に結び直す
  a.instance_variable_set(:@emem, a.mem) unless h[:@emem]   # 古い .snap（バンクの仕組みの前）
  a
end
