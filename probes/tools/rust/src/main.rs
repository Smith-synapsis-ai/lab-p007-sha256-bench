// git2-rs probe (Smith Lab, LAB-P007).
use std::env;

fn check(name: &str, ok: bool, detail: &str, main: bool) -> bool {
    let d: String = detail.replace('|', "/").replace('\n', " ").chars().take(350).collect();
    println!("CHECK|{}|{}|{}|{}", ok as i32, name, d, main as i32);
    ok
}
fn short(h: &str) -> String { if h.len() > 12 { format!("{}…{}", &h[..8], &h[h.len()-4..]) } else { h.to_string() } }
fn hex64(h: &str) -> bool { h.len() == 64 && h.chars().all(|c| c.is_ascii_hexdigit()) }

fn probe(label: &str, r: &git2::Repository, expect: &str, count: usize, main: bool) {
    match r.head().and_then(|h| h.peel_to_commit()) {
        Err(e) => { check(&format!("{label}: HEAD"), false, &e.to_string(), main); }
        Ok(c) => {
            let h = c.id().to_string();
            check(&format!("{label}: HEAD is 64 hex and equals the CLI"), hex64(&h) && h == expect, &format!("HEAD {} vs CLI {}", short(&h), short(expect)), main);
            let n = r.revwalk().and_then(|mut w| { w.push_head()?; Ok(w.count()) });
            match n { Ok(n) => { check(&format!("{label}: walk the log"), n == count, &format!("{n} commits (CLI {count})"), main); }
                      Err(e) => { check(&format!("{label}: walk the log"), false, &e.to_string(), main); } }
            let b = c.tree().and_then(|t| t.get_path(std::path::Path::new("README.md"))).and_then(|e| r.find_blob(e.id()));
            match b { Ok(b) => { check(&format!("{label}: read a blob"), b.content().starts_with(b"# lab-p007"), &format!("README blob {}", short(&b.id().to_string())), false); }
                      Err(e) => { check(&format!("{label}: read a blob"), false, &e.to_string(), false); } }
        }
    }
}

fn main() {
    let a: Vec<String> = env::args().collect();
    let (cli, url, dest, expect) = (&a[1], &a[2], &a[3], &a[4]);
    let count: usize = a[5].parse().unwrap();
    println!("libgit2 {:?}", git2::Version::get().libgit2_version());
    match git2::Repository::open(cli) {
        Ok(r) => { check("open a git-CLI clone", true, "Repository::open ok", true); probe("CLI clone", &r, expect, count, true); }
        Err(e) => { check("open a git-CLI clone", false, &e.to_string(), true); }
    }
    match git2::Repository::clone(url, dest) {
        Ok(r) => { check("clone over HTTPS", true, "Repository::clone ok", false); probe("git2 clone", &r, expect, count, false); }
        Err(e) => { check("clone over HTTPS", false, &e.to_string(), false); }
    }
    let local = format!("{}-local", dest);
    match git2::Repository::clone(&format!("file://{}", cli), &local) {
        Ok(r) => { check("clone from a local file:// SHA-256 repo", true, "Repository::clone ok", false); probe("git2 local clone", &r, expect, count, false); }
        Err(e) => { check("clone from a local file:// SHA-256 repo", false, &e.to_string(), false); }
    }
    println!("DONE");
}
