// go-git probe (Smith Lab, LAB-P007). Build with -tags v6 handled by sed on the import path.
package main

import (
	"fmt"
	"os"
	"regexp"
	"strconv"
	"strings"

	git "github.com/go-git/go-git/v5"
	"github.com/go-git/go-git/v5/plumbing/object"
)

var hex64 = regexp.MustCompile(`^[0-9a-f]{64}$`)

func check(name string, ok bool, detail string, main bool) bool {
	b := func(x bool) int { if x { return 1 }; return 0 }
	detail = strings.ReplaceAll(strings.ReplaceAll(detail, "|", "/"), "\n", " ")
	if len(detail) > 350 { detail = detail[:350] }
	fmt.Printf("CHECK|%d|%s|%s|%d\n", b(ok), name, detail, b(main))
	return ok
}
func short(h string) string { if len(h) > 12 { return h[:8] + "…" + h[len(h)-4:] }; return h }

func probe(label string, r *git.Repository, expect string, count int, main bool) {
	ref, err := r.Head()
	if err != nil { check(label+": HEAD", false, "Head(): "+err.Error(), main); return }
	h := ref.Hash().String()
	check(label+": HEAD is 64 hex and equals the CLI", hex64.MatchString(h) && h == expect, "HEAD "+short(h)+" vs CLI "+short(expect), main)
	it, err := r.Log(&git.LogOptions{From: ref.Hash()})
	if err != nil { check(label+": walk the log", false, "Log(): "+err.Error(), main); return }
	n := 0
	err = it.ForEach(func(c *object.Commit) error { n++; return nil })
	check(label+": walk the log", err == nil && n == count, fmt.Sprintf("%d commits (CLI %d) err=%v", n, count, err), main)
	c, err := r.CommitObject(ref.Hash())
	if err != nil { check(label+": read a blob", false, "CommitObject(): "+err.Error(), false); return }
	f, err := c.File("README.md")
	if err != nil { check(label+": read a blob", false, "File(): "+err.Error(), false); return }
	s, err := f.Contents()
	check(label+": read a blob", err == nil && strings.HasPrefix(s, "# lab-p007"), fmt.Sprintf("README blob %s err=%v", short(f.Hash.String()), err), false)
}

func main() {
	cli, url, dest, expect := os.Args[1], os.Args[2], os.Args[3], os.Args[4]
	count, _ := strconv.Atoi(os.Args[5])
	r, err := git.PlainOpen(cli)
	if check("PlainOpen a git-CLI clone", err == nil, fmt.Sprintf("err=%v", err), true) {
		probe("CLI clone", r, expect, count, true)
	}
	c, err := git.PlainClone(dest, false, &git.CloneOptions{URL: url})
	if check("PlainClone over HTTPS", err == nil, fmt.Sprintf("err=%v", err), false) {
		probe("go-git clone", c, expect, count, false)
	}
	fmt.Println("DONE")
}
