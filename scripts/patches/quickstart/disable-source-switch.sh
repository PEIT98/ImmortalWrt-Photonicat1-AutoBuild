#!/bin/sh
# 仅调整编译树中的 QuickStart：屏蔽旧切源入口和 POST，保留首页状态与网口功能。
set -eu

package=${1:?需要 luci-app-quickstart 构建目录}
bundle="$package/htdocs/luci-static/quickstart/app.js"
proxy="$package/luasrc/controller/istore_backend.lua"
init="${package%/luci-app-quickstart}/quickstart/files/quickstart.init"
test -f "$bundle" && test -f "$proxy" && test -f "$init"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 上游入口 index.js 现加载 app.js；切源卡片在 app.js 中，匹配必须唯一。
perl -0777 -pe '
  BEGIN {
    $card = q|,{id:"tool-source",zh:"软件源配置",en:"Software sources",detail:"软件包镜像",detailEn:"Package mirrors",glyph:"layers",path:"",kind:"tool",tone:"violet",tool:"source"}|;
    $favorite = q|,"tool-source"|;
  }
  $a = s/\Q$card\E//g;
  $b = s/\Q$favorite\E//g;
  END { die "QuickStart 软件源入口已变化\n" unless $a == 1 && $b == 1 }
' "$bundle" > "$tmp/app.js"

awk '
  /^function istore_backend\(\)/ {
    n++
    print
    print "  -- Pwrt 的软件源只由光影猫管理修改；旧 QuickStart 切源会写入 OpenWrt 地址。"
    print "  local path = (http.getenv(\"REQUEST_URI\") or \"\"):match(\"^[^?]*\")"
    print "  if http.getenv(\"REQUEST_METHOD\") == \"POST\" and"
    print "      path:match(\"/istore/guide/soft%-source/?$\") then"
    print "    http.status(403, \"Forbidden\")"
    print "    http.prepare_content(\"application/json\")"
    print "    http.write_json({success=1, error=\"请到光影猫管理修改软件源\"})"
    print "    return"
    print "  end"
    next
  }
  { print }
  END { if (n != 1) exit 1 }
' "$proxy" > "$tmp/istore_backend.lua"

awk '
  /^[[:space:]]*procd_open_instance[[:space:]]*$/ {
    n++
    print
    print "\tprocd_set_param env \"PATH=/usr/libexec/quickstart/compat:/usr/sbin:/usr/bin:/sbin:/bin\""
    next
  }
  { print }
  END { if (n != 1) exit 1 }
' "$init" > "$tmp/quickstart.init"

if command -v luac >/dev/null 2>&1; then luac -p "$tmp/istore_backend.lua"; fi
sh -n "$tmp/quickstart.init"
cp "$tmp/app.js" "$bundle"
cp "$tmp/istore_backend.lua" "$proxy"
cp "$tmp/quickstart.init" "$init"
