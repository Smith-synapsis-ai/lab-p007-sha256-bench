# Rugged probe (Smith Lab, LAB-P007).
require "rugged"
cli, url, dest, expect, count = ARGV; count = count.to_i
def check(n, ok, d, main = true)
  d = d.to_s.tr("|", "/").tr("\n", " ")[0, 350]
  puts "CHECK|#{ok ? 1 : 0}|#{n}|#{d}|#{main ? 1 : 0}"; ok
end
def probe(label, r, expect, count, main)
  h = r.head.target_id
  check("#{label}: HEAD is 64 hex and equals the CLI", h =~ /\A\h{64}\z/ && h == expect, "HEAD #{h}", main)
  w = Rugged::Walker.new(r); w.push(r.head.target_id); n = w.count
  check("#{label}: walk the log", n == count, "#{n} commits (CLI #{count})", main)
rescue => e
  check("#{label}: HEAD/log", false, "#{e.class}: #{e.message}", main)
end
puts "libgit2 #{Rugged.libgit2_version.join('.')}"
begin
  r = Rugged::Repository.new(cli); check("open a git-CLI clone", true, "Repository.new ok"); probe("CLI clone", r, expect, count, true)
rescue => e
  check("open a git-CLI clone", false, "#{e.class}: #{e.message}")
end
begin
  r = Rugged::Repository.clone_at(url, dest); check("clone over HTTPS", true, "clone_at ok", false); probe("Rugged clone", r, expect, count, false)
rescue => e
  check("clone over HTTPS", false, "#{e.class}: #{e.message}", false)
end
puts "DONE"
