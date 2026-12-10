#!/usr/bin/env python3
"""xfer/app (#151) strings: prototype look palettes, the 圣诞 (XMAS) look, the photo-check skip button and the
圣诞寻树 client (route picker, finale card, my cards). These entries were hand-added on the PR branch; train-fix
moved them into this script so the catalog can be regenerated on any base instead of merging JSON by hand.
English count strings carry plural variations / substitutions (tools/add_i18n_r1_plurals.py and
tools/add_i18n_r2_substitutions.py rules). The train-fix literals (xmasHunt.*, chapterGate.*) are added by
tools/add_train_fix_151_localizations.py.

Idempotent. Inserts only its own entries into Resources/Localizable.xcstrings, in the catalog's own layout.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: the full catalog entry.
E = json.loads('''
{
 "fixr8.look.style.cyber": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "City"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "夜城"
    }
   }
  }
 },
 "mpd.look.palette.cyber.blue": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Overcast"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "阴天"
    }
   }
  }
 },
 "mpd.look.palette.cyber.default": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Night"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "夜晚"
    }
   }
  }
 },
 "mpd.look.palette.cyber.red": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Dawn"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "黎明"
    }
   }
  }
 },
 "mpd.look.palette.cyber.white": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Daytime"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "白天"
    }
   }
  }
 },
 "mpd.look.palette.cyber.xmas": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Night"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "夜晚"
    }
   }
  }
 },
 "mpd.look.palette.cyber.yellow": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Dusk"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "黄昏"
    }
   }
  }
 },
 "mpd.look.palette.paper.blue": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Kraft paper"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "牛皮纸"
    }
   }
  }
 },
 "mpd.look.palette.paper.default": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Black gold paper"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "乌金笺"
    }
   }
  }
 },
 "mpd.look.palette.paper.red": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Ruled letter paper"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "红格信笺"
    }
   }
  }
 },
 "mpd.look.palette.paper.white": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Rice paper"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "宣纸"
    }
   }
  }
 },
 "mpd.look.palette.paper.xmas": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Black gold paper"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "乌金笺"
    }
   }
  }
 },
 "mpd.look.palette.paper.yellow": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Old paper"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "旧纸"
    }
   }
  }
 },
 "mpd.look.palette.survival.blue": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Snow"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "雪"
    }
   }
  }
 },
 "mpd.look.palette.survival.default": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Thunderstorm"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "雷暴"
    }
   }
  }
 },
 "mpd.look.palette.survival.red": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Sandstorm"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "沙尘暴"
    }
   }
  }
 },
 "mpd.look.palette.survival.white": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Fog"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "雾"
    }
   }
  }
 },
 "mpd.look.palette.survival.xmas": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Thunderstorm"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "雷暴"
    }
   }
  }
 },
 "mpd.look.palette.survival.yellow": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Clear"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "晴"
    }
   }
  }
 },
 "mpd.look.palette.xmas": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Christmas"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "圣诞"
    }
   }
  }
 },
 "mpd.look.style.cyber": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "City"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "夜城"
    }
   }
  }
 },
 "playkit.photo.skipShot": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Skip photo"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "跳过拍照"
    }
   }
  }
 },
 "xmasHunt.card.keep": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Keep it"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "收好了"
    }
   }
  }
 },
 "xmasHunt.card.prizeKicker": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "This card can be exchanged for"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "这张卡可以领取"
    }
   }
  }
 },
 "xmasHunt.card.prizeWhere %@ %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "%1$@ · before %2$@ · claim code"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "%1$@ · %2$@前 · 领取码"
    }
   }
  }
 },
 "xmasHunt.card.save": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Save to Photos"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "保存到相册"
    }
   }
  }
 },
 "xmasHunt.card.saveFailed": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Could not save, try again"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "没存上，再试一次"
    }
   }
  }
 },
 "xmasHunt.card.saved": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Saved"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "已保存"
    }
   }
  }
 },
 "xmasHunt.card.share": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Send to a friend"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "发给朋友"
    }
   }
  }
 },
 "xmasHunt.card.shareTitle": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "My Christmas card"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "我的圣诞卡"
    }
   }
  }
 },
 "xmasHunt.cards.code %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Claim code %@"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "领取码 %@"
    }
   }
  }
 },
 "xmasHunt.cards.count %lld": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "variations": {
     "plural": {
      "one": {
       "stringUnit": {
        "state": "translated",
        "value": "%lld card"
       }
      },
      "other": {
       "stringUnit": {
        "state": "translated",
        "value": "%lld cards"
       }
      }
     }
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "%lld 张"
    }
   }
  }
 },
 "xmasHunt.cards.empty": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "No Christmas cards yet"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "还没有圣诞卡"
    }
   }
  }
 },
 "xmasHunt.cards.mine": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "My Christmas cards"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "我的圣诞卡"
    }
   }
  }
 },
 "xmasHunt.city.counts %lld %lld": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "%#@route@ · %2$lld trees"
    },
    "substitutions": {
     "route": {
      "argNum": 1,
      "formatSpecifier": "lld",
      "variations": {
       "plural": {
        "one": {
         "stringUnit": {
          "state": "translated",
          "value": "%arg route"
         }
        },
        "other": {
         "stringUnit": {
          "state": "translated",
          "value": "%arg routes"
         }
        }
       }
      }
     }
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "%1$lld 条路线 · %2$lld 棵树"
    }
   }
  }
 },
 "xmasHunt.city.footer": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Pick a city, then a route on its map. Each route is its own ticket."
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "先选城市，再在地图上选一条路线。每条路线单独购买。"
    }
   }
  }
 },
 "xmasHunt.city.hint": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Tap a route on the map, or one below"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "点地图上的路线，或下面的一条"
    }
   }
  }
 },
 "xmasHunt.city.title %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "%@ · Christmas tree hunt"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "%@ · 圣诞寻树"
    }
   }
  }
 },
 "xmasHunt.done.another": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Walk another route"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "再走一条"
    }
   }
  }
 },
 "xmasHunt.done.ending %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "This story has two endings. You saw “%@”; next time you can follow the other ghost."
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "这个故事有两个结局 · 你看到了「%@」，下次可以跟另一个幽灵走。"
    }
   }
  }
 },
 "xmasHunt.done.home": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Back to home"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "回到首页"
    }
   }
  }
 },
 "xmasHunt.done.kept": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "The card and its claim code are saved on this phone."
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "圣诞卡和领取码都存在本机。"
    }
   }
  }
 },
 "xmasHunt.done.title": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Tonight's Christmas trees are all kept"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "今晚的圣诞树都收好了"
    }
   }
  }
 },
 "xmasHunt.entry.meta %lld %lld": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "%#@city@ · %2$lld Christmas trees · a Dickens Christmas story"
    },
    "substitutions": {
     "city": {
      "argNum": 1,
      "formatSpecifier": "lld",
      "variations": {
       "plural": {
        "one": {
         "stringUnit": {
          "state": "translated",
          "value": "%arg city"
         }
        },
        "other": {
         "stringUnit": {
          "state": "translated",
          "value": "%arg cities"
         }
        }
       }
      }
     }
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "%1$lld 座城 · %2$lld 棵圣诞树 · 一个狄更斯的圣诞故事"
    }
   }
  }
 },
 "xmasHunt.finale.greeting": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Merry Christmas"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "圣诞快乐"
    }
   }
  }
 },
 "xmasHunt.finale.makeCard": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Make the Christmas card"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "拼成圣诞卡"
    }
   }
  }
 },
 "xmasHunt.finale.walked %lld %lld": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Tonight you walked past %1$lld trees and took %#@photo@"
    },
    "substitutions": {
     "photo": {
      "argNum": 2,
      "formatSpecifier": "lld",
      "variations": {
       "plural": {
        "one": {
         "stringUnit": {
          "state": "translated",
          "value": "%arg photo"
         }
        },
        "other": {
         "stringUnit": {
          "state": "translated",
          "value": "%arg photos"
         }
        }
       }
      }
     }
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "这一晚，你们走过 %1$lld 棵树，拍下 %2$lld 张"
    }
   }
  }
 },
 "xmasHunt.finale.wish": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "May every one of us be safe and happy"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "愿我们每一个人，都平安喜乐"
    }
   }
  }
 },
 "xmasHunt.rest.at %@ %lld": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Sit down at %1$@ first: the next stretch is about %2$lld m"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "先在 %1$@ 坐一下：下一段约 %2$lld 米"
    }
   }
  }
 },
 "xmasHunt.rest.generic %lld": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "A long stretch next (about %lld m): rest first if anyone is tired"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "下一段较长（约 %lld 米），累了先歇一下再走"
    }
   }
  }
 },
 "xmasHunt.resume.again": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "See it again"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "再看一遍"
    }
   }
  }
 },
 "xmasHunt.resume.continue": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Continue"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "继续"
    }
   }
  }
 },
 "xmasHunt.route.a11y %@ %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Route %1$@: %2$@"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "路线 %1$@：%2$@"
    }
   }
  }
 },
 "xmasHunt.route.back": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Back"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "返回"
    }
   }
  }
 },
 "xmasHunt.route.choose": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Choose this route"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "选择这条路线"
    }
   }
  }
 },
 "xmasHunt.route.from %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Starts at %@"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "从 %@ 出发"
    }
   }
  }
 },
 "xmasHunt.route.notOnSale": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "This route is not on sale yet."
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "这条路线还没上架。"
    }
   }
  }
 },
 "xmasHunt.title": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Christmas tree hunt"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "圣诞寻树"
    }
   }
  }
 },
 "xmasHunt.tree.paid %@": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "Ticket needed %@"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "需购票 %@"
    }
   }
  }
 },
 "xmasHunt.unavailable": {
  "extractionState": "manual",
  "localizations": {
   "en": {
    "stringUnit": {
     "state": "translated",
     "value": "The tree hunt is not available right now"
    }
   },
   "zh-Hans": {
    "stringUnit": {
     "state": "translated",
     "value": "圣诞寻树暂时打不开"
    }
   }
  }
 }
}
''')


def block(key, value):
    # Same layout as the catalog's Xcode-written entries (`"key" : {`, two-space indent), so the
    # rest of the file is left byte-for-byte as it is.
    text = json.dumps({key: value}, ensure_ascii=False, indent=2, separators=(',', ' : '))
    return ['  ' + line for line in text.splitlines()[1:-1]]


HEAD = re.compile(r'^    ("(?:[^"\\]|\\.)*") ?: ?\{$')


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    catalog = json.loads(text)
    lines = text.split('\n')
    written = 0
    for key, want in sorted(E.items()):
        if catalog['strings'].get(key) == want:
            continue
        starts = [(json.loads(m.group(1)), i) for i, m in ((i, HEAD.match(l)) for i, l in enumerate(lines)) if m]
        new = block(key, want)
        old = next((i for k, i in starts if k == key), None)
        if old is not None:
            end = next(j for j in range(old, len(lines)) if lines[j] in ('    }', '    },'))
            if lines[end].endswith(','):
                new[-1] += ','
            lines[old:end + 1] = new
        else:
            after = next((i for k, i in starts if k > key), None)
            if after is None:
                last = max(i for _, i in starts)
                end = next(j for j in range(last, len(lines)) if lines[j] in ('    }', '    },'))
                lines[end] = '    },'
                lines[end + 1:end + 1] = new
            else:
                new[-1] += ','
                lines[after:after] = new
        written += 1
        catalog = json.loads('\n'.join(lines))
    path.write_text('\n'.join(lines), encoding='utf-8')
    json.loads(path.read_text(encoding='utf-8'))
    print(f'{written} of {len(E)} strings written')


if __name__ == '__main__':
    main()
