#!/bin/bash
# Tries claude-made.pl in a home folder that only this test uses.
here="$(cd "$(dirname "$0")/.." && pwd)"; H="$(mktemp -d)" && [ -d "$H" ] && H="$(cd "$H" && pwd -P)" || exit 1; trap 'rm -rf "$H"' EXIT
ok=0; bad=0; is() { if eval "$2"; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "  FAILED: $1"; fi; }
mkdir -p "$H/.claude/projects/-x" "$H/rocket/node_modules/a" "$H/rocket/src" "$H/Documents/Trip Plan" "$H/far" "$H/heredoc"
echo '# Rocket Clock' > "$H/rocket/README.md"; echo hi > "$H/rocket/src/a.txt"; echo x > "$H/rocket/node_modules/a/b"; echo k > "$H/rocket/.env"; echo t > "$H/rocket/src/tokenizer.js"
echo 'ID=nl.test.rocket' > "$H/rocket/install.sh"; echo t > "$H/Documents/Trip Plan/plan.md"; echo z > "$H/far/z"; ln -s "$H/far" "$H/linked"; echo s > "$H/loose.sh"; echo t > "$H/.my_token"; echo h > "$H/heredoc/made.txt"
{
  printf '{"type":"assistant","cwd":"%s","message":{"content":[{"type":"tool_use","id":"1","name":"Write","input":{"content":"say \\"file_path\\":\\"/no\\"","file_path":"%s/rocket/src/a.txt"}}]}}\n' "$H" "$H"
  printf '{"type":"assistant","cwd":"%s","message":{"content":[{"type":"tool_use","id":"2","name":"Edit","input":{"file_path":"%s/Documents/Trip Plan/plan.md"}}]}}\n' "$H" "$H"
  printf '{"type":"assistant","cwd":"%s","message":{"content":[{"type":"tool_use","id":"3","name":"Write","input":{"file_path":"%s/linked/z"}},{"type":"tool_use","id":"4","name":"Write","input":{"file_path":"%s/loose.sh"}},{"type":"tool_use","id":"5","name":"Write","input":{"file_path":"%s/.my_token"}},{"type":"tool_use","id":"6","name":"Write","input":{"file_path":"/etc/hosts"}},{"type":"tool_use","id":"7","name":"Write","input":{"file_path":"%s/gone.txt"}}]}}\n' "$H" "$H" "$H" "$H" "$H"
  printf '{"type":"assistant","cwd":"%s","message":{"content":[{"type":"tool_use","id":"8","name":"Bash","input":{"command":"cd ~/heredoc \\u0026\\u0026 cat > made.txt <<'"'EOF'"'\\ncat > ~/far/z\\nEOF\\necho done","description":"x"}}]}}\n' "$H"
} > "$H/.claude/projects/-x/c.jsonl"
out="$(HOME="$H" perl "$here/packaging/claude-made.pl" nl.test.rocket nl.other)"
is "a project with its name and its script" "grep -q \$'^project\t$H/rocket\t4\t.*\tinstall.sh\tRocket Clock\$' <<< \"\$out\""
is "a file Claude wrote" "grep -q \$'^file\t$H/rocket/src/a.txt\t' <<< \"\$out\""
is "a folder with a space, inside Documents" "grep -q \$'^project\t$H/Documents/Trip Plan\t1\t' <<< \"\$out\""
is "a file made in a command" "grep -q \$'^file\t$H/heredoc/made.txt\t' <<< \"\$out\""
is "a loose file" "grep -q \$'^file\t$H/loose.sh\t.*\t-\$' <<< \"\$out\""
is "an app belongs to its project" "grep -q \$'^app\tnl.test.rocket\t$H/rocket\$' <<< \"\$out\" && ! grep -q nl.other <<< \"\$out\""
is "no links, no keys, nothing outside, nothing that is gone" "! grep -qE '/far|/linked|token|/etc|gone|/no' <<< \"\$out\""
list="$(printf 'rocket\nDocuments/Trip Plan\n../etc\n/etc/hosts\nlinked\nloose.sh\n.my_token\n' | HOME="$H" perl "$here/packaging/claude-made.pl" --pack 2> "$H/left" | tar -tf - | LC_ALL=C sort | tr '\n' '|')"
is "packs what was asked, without junk and keys: $list" "[ \"\$list\" = 'Documents/Trip Plan/|Documents/Trip Plan/plan.md|loose.sh|rocket/|rocket/README.md|rocket/install.sh|rocket/src/|rocket/src/a.txt|rocket/src/tokenizer.js|' ]"
is "says what it left out" "[ \"\$(LC_ALL=C sort \"$H/left\" | tr '\t\n' ' |')\" = 'left .my_token|left rocket/.env|' ]"
is "takes keys when you ask" "printf 'rocket\n' | HOME=\"$H\" perl \"$here/packaging/claude-made.pl\" --pack --keys | tar -tf - | grep -q 'rocket/.env'"
echo "  $ok of $((ok + bad)) checks for claude-made.pl passed"; [ "$bad" -eq 0 ]
