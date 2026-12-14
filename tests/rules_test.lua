-- plain lua. not part of the cart.
-- from the repo root: lua5.4 tests/rules_test.lua

local function read_cart()
  local paths = {"card_dungeon/card_dungeon.lua"}
  local script = arg and arg[0] or ""
  local dir = script:match("^(.*)[/\\]")
  if dir then
    local root = dir:match("^(.*)[/\\]") or "."
    paths[#paths + 1] = root .. "/card_dungeon/card_dungeon.lua"
  end
  for _, path in ipairs(paths) do
    local f = io.open(path, "r")
    if f then
      local src = f:read("*a")
      f:close()
      return src
    end
  end
  error("run from the repo root: lua5.4 tests/rules_test.lua")
end

local function preprocess(src)
  src = src:gsub("([%w_%.]+)%s*%-=", "%1=%1-")
  src = src:gsub("([%w_%.]+)%s*%+=", "%1=%1+")
  return src
end

function flr(x) return math.floor(x) end
function rnd(x) return math.random() * (x or 1) end
function srand(s) math.randomseed(s) end
function add(t, v) t[#t + 1] = v return v end
function deli(t, i)
  i = i or #t
  local v = t[i]
  table.remove(t, i)
  return v
end
function all(t)
  local i = 0
  return function()
    i = i + 1
    return t[i]
  end
end
function tostr(x) return tostring(x) end
function max(a, b) return math.max(a, b) end
function min(a, b) return math.min(a, b) end
function abs(x) return math.abs(x) end
function band() return 0 end
function stat() return 0 end
function poke() end
function cls() end
function cartdata() end
local cartmem = {}
function dget(i) return cartmem[i] or 0 end
function dset(i, v) cartmem[i] = v end
local say = print
function print() end
function spr() end
function pal() end
function rect() end
function rectfill() end
function line() end
function pset() end
function sfx() end

local held = {}
function btn(i) return held[i] == true end

local src = preprocess(read_cart())
local loadfn = loadstring or load
local chunk, err = loadfn(src, "card_dungeon.lua")
if not chunk then error(err) end
chunk()

local function eq(a, b, msg)
  if a ~= b then
    error(msg .. " expected " .. tostring(b) .. " got " .. tostring(a))
  end
end

local function card(s, r, id)
  return make_card(s, r, id or 0)
end

local function has(list, c)
  for _, d in ipairs(list) do
    if d == c then return true end
  end
  return false
end

local function weapon_cases()
  eq(can_weapon(card(suit_s, 14)), false, "no weapon yet")

  new_game(nil, {
    card(suit_d, 10, 1),
    card(suit_c, 6, 2),
    card(suit_s, 6, 3),
    card(suit_s, 7, 4),
    card(suit_d, 9, 5),
    card(suit_h, 2, 6),
    card(suit_h, 2, 7),
    card(suit_h, 2, 8),
  })
  eq(act_take(1), true, "equip")
  eq(g.weapon.card.rank, 10, "printed rank")
  eq(#g.weapon.slain, 0, "fresh stack")
  eq(can_weapon(card(suit_s, 14)), true, "fresh fights anything")
  eq(fight_damage(card(suit_s, 14), true), 4, "14-10")
  anims = {}
  anim_from(g.last)
  eq(anims[1].k, "slide", "equip slide")
  eq(anims[1].slot, 1, "equip slot")

  act_take(2)
  eq(g.phase, "fight", "aim")
  eq(act_fight(true), true, "kill 6")
  eq(g.hp, 20, "6 under 10 is free")
  eq(g.weapon.card.rank, 10, "rank stays")
  eq(#g.weapon.slain, 1, "one slain")
  eq(g.weapon.slain[1].rank, 6, "stacked 6")
  eq(can_weapon(card(suit_s, 6)), true, "equal is allowed")
  eq(can_weapon(card(suit_s, 5)), true, "weaker is allowed")
  eq(can_weapon(card(suit_s, 7)), false, "stronger is refused")
  anims = {}
  anim_from(g.last)
  eq(anims[1].k, "hit", "fight step")
  eq(anims[1].wpn, true, "used weapon")
  eq(anims[1].n, 0, "no damage number")
  eq(anims[1].a, g.hp, "bar start")
  eq(anims[1].b, g.hp, "bar end")

  act_take(3)
  eq(act_fight(true), true, "second 6")
  eq(g.hp, 20, "second 6 free")
  eq(#g.weapon.slain, 2, "two slain")
  eq(g.weapon.slain[2].rank, 6, "limit still 6")
  eq(g.weapon.card.rank, 10, "rank still 10")
  eq(g.room[4].rank, 7, "7 carried")

  act_take(4)
  local hp = g.hp
  local n = #g.weapon.slain
  eq(act_fight(true), false, "7 refused")
  eq(g.phase, "fight", "still aiming")
  eq(g.hp, hp, "refused costs nothing")
  eq(#g.weapon.slain, n, "refused does not stack")
  anims = {}
  anim_from(g.last)
  eq(#anims, 0, "illegal fight queues nothing")
  eq(act_fight(false), true, "barehand the 7")
  eq(g.hp, hp - 7, "bare damage")
  eq(#g.weapon.slain, n, "barehand leaves the stack")
  eq(g.weapon.card.rank, 10, "barehand leaves the rank")

  local old = g.weapon.card
  local a = g.weapon.slain[1]
  local b = g.weapon.slain[2]
  local slot
  for i = 1, 4 do
    if g.room[i] and g.room[i].suit == suit_d then slot = i end
  end
  eq(slot ~= nil, true, "replacement weapon dealt")
  act_take(slot)
  eq(g.weapon.card.rank, 9, "new weapon")
  eq(#g.weapon.slain, 0, "new stack empty")
  eq(has(g.discard, old), true, "old weapon discarded")
  eq(has(g.discard, a), true, "stack card discarded")
  eq(has(g.discard, b), true, "other stack card discarded")
end

local function equal_does_not_break()
  new_game(nil, {
    card(suit_d, 8, 1),
    card(suit_s, 8, 2),
    card(suit_h, 2, 3),
    card(suit_h, 2, 4),
  })
  act_take(1)
  act_take(2)
  eq(fight_damage(g.room[2], true), 0, "8-8")
  eq(act_fight(true), true, "equal hit")
  eq(g.weapon ~= nil, true, "weapon stays")
  eq(g.weapon.card.rank, 8, "rank unchanged")
  eq(g.weapon.slain[1].rank, 8, "equal stacked")
  eq(g.hp, 20, "no damage")
end

local function ace_damage()
  new_game(nil, {
    card(suit_d, 5, 1),
    card(suit_s, 14, 2),
    card(suit_h, 2, 3),
    card(suit_h, 2, 4),
  })
  act_take(1)
  act_take(2)
  eq(preview_fight(true).damage, 9, "preview 14-5")
  eq(act_fight(true), true, "ace")
  eq(g.hp, 11, "took 9")
  eq(g.weapon.card.rank, 5, "5 stays a 5")
  eq(g.weapon.slain[1].id, 2, "ace is on the weapon")
  anims = {}
  anim_from(g.last)
  eq(anims[1].k, "hit", "ace hit")
  eq(anims[1].n, -9, "float -9")
  eq(anims[1].a, 20, "bar from 20")
  eq(anims[1].b, 11, "bar to 11")
end

local function scoring()
  new_game(nil, {card(suit_h, 7, 1)})
  eq(g.must_clear, true, "last card")
  eq(can_act_avoid(), false, "cannot avoid the end")
  act_take(1)
  eq(g.phase, "win", "potion clears")
  eq(g.last.healed, 0, "already full")
  eq(g.bonus, 7, "full rank, not the heal")
  eq(g.score, 27, "20+7")
  anims = {}
  anim_from(g.last)
  eq(#anims, 0, "zero heal does not float")

  new_game(nil, {card(suit_h, 8, 1)})
  g.hp = 16
  act_take(1)
  eq(g.hp, 20, "topped off")
  eq(g.last.healed, 4, "only 4 healed")
  eq(g.bonus, 8, "bonus is the whole potion")
  eq(g.score, 28, "20+8")
  anims = {}
  anim_from(g.last)
  eq(anims[1].k, "pip", "heal step")
  eq(anims[1].n, 4, "float +4")
  eq(anims[1].a, 16, "bar from 16")
  eq(anims[1].b, 20, "bar to 20")

  new_game(nil, {card(suit_h, 5, 1), card(suit_h, 9, 2)})
  act_take(1)
  eq(g.phase, "play", "one card left")
  act_take(2)
  eq(g.last.wasted, true, "second potion wasted")
  eq(g.phase, "win", "wasted potion ends the run")
  eq(g.bonus, 9, "wasted potion still counts")
  eq(g.score, 29, "20+9")

  new_game(nil, {
    card(suit_s, 14, 1),
    card(suit_c, 10, 2),
    card(suit_h, 2, 3),
    card(suit_d, 3, 4),
    card(suit_s, 9, 5),
    card(suit_c, 13, 6),
    card(suit_h, 8, 7),
  })
  g.hp = 3
  act_take(1)
  act_fight(false)
  eq(g.phase, "dead", "overkill dies")
  eq(g.hp, -11, "3-14")
  eq(g.penalty, 22, "9+13 only")
  eq(g.penalty_n, 2, "two dungeon monsters")
  eq(g.score, -33, "-11-22")
  eq(room_count(), 3, "room not scored")

  new_game(nil, {
    card(suit_d, 2, 1),
    card(suit_s, 14, 2),
    card(suit_h, 2, 3),
    card(suit_c, 3, 4),
    card(suit_s, 9, 5),
    card(suit_c, 13, 6),
  })
  g.hp = 3
  act_take(1)
  act_take(2)
  act_fight(true)
  eq(g.phase, "dead", "weapon kill can be fatal")
  eq(g.hp, -9, "3-(14-2)")
  eq(g.penalty, 22, "killer is on the weapon, not in the penalty")
  eq(g.weapon.slain[1].rank, 14, "ace stacked")
  eq(g.score, -31, "-9-22")

  new_game(nil, {
    card(suit_s, 14, 1),
    card(suit_c, 14, 2),
    card(suit_c, 13, 3),
    card(suit_s, 13, 4),
    card(suit_s, 12, 5),
  })
  eq(act_forfeit(), true, "forfeit")
  eq(g.phase, "dead", "forfeit ends")
  eq(g.hp, 20, "forfeit keeps hp")
  eq(g.penalty, 12, "only the face-down 12")
  eq(g.score, 8, "20-12")
  eq(g.last.kind, "forfeit", "forfeit event")

  new_game(nil, {
    card(suit_s, 9, 1),
    card(suit_h, 2, 2),
    card(suit_h, 2, 3),
    card(suit_h, 2, 4),
    card(suit_s, 8, 5),
  })
  act_take(1)
  eq(g.phase, "fight", "forfeit from a fight")
  eq(act_forfeit(), true, "forfeit the fight")
  eq(g.phase, "dead", "fight forfeit dies")
  eq(g.pending, nil, "no longer aiming")
  eq(g.room[1].rank, 9, "aimed monster stays")
  eq(g.penalty, 8, "room monster not scored")
  eq(g.score, 12, "20-8")
end

local function avoid_and_input()
  local deck = {}
  for i = 1, 16 do
    deck[i] = card(suit_h, 2 + (i % 5), i)
  end
  new_game(nil, deck)
  eq(act_avoid(), true, "first avoid")
  eq(act_avoid(), false, "no second avoid")

  anims = {}
  anim_t = 0
  held = {}
  dbg_was = {}
  dbg_focus = "cards"
  new_game(nil, {
    card(suit_s, 8, 1),
    card(suit_h, 2, 2),
    card(suit_h, 2, 3),
    card(suit_h, 2, 4),
    card(suit_h, 2, 5),
  })
  act_take(1)
  eq(g.phase, "fight", "setup fight")
  held[3] = true
  _update()
  eq(g.phase, "fight", "down does not leave the fight")
  eq(dbg_focus, "cards", "down does not focus give-up")
  held[3] = false

  anims = {{k = "pip", d = 5}, {k = "pip", d = 5}}
  anim_t = 0
  dbg_was = {}
  held[5] = true
  _update()
  eq(#anims, 0, "x skips the queue")
  held[5] = false
  anims = {}
end

local function conserve(tag)
  local seen = {}
  local n = 0
  local function mark(c)
    if not c then return end
    n = n + 1
    if seen[c] then error(tag .. " duplicate card") end
    seen[c] = true
  end
  for _, c in ipairs(g.dungeon) do mark(c) end
  for _, c in ipairs(g.discard) do mark(c) end
  for i = 1, 4 do mark(g.room[i]) end
  if g.weapon then
    mark(g.weapon.card)
    if g.weapon.card.suit ~= suit_d then error(tag .. " weapon suit") end
    for _, c in ipairs(g.weapon.slain) do mark(c) end
    for i = 2, #g.weapon.slain do
      if g.weapon.slain[i].rank > g.weapon.slain[i - 1].rank then
        error(tag .. " stack rose")
      end
    end
  end
  if n ~= 44 then error(tag .. " count " .. n) end
end

local function fuzz()
  local wins, deads = 0, 0
  for game = 1, 300 do
    local tag = "game " .. game
    new_game(game)
    local born = {}
    local guard = 0
    while g.phase == "play" or g.phase == "fight" do
      guard = guard + 1
      if guard > 120 then error(tag .. " stuck") end
      conserve(tag)
      if g.hp > 20 then error(tag .. " hp " .. g.hp) end
      if g.weapon then
        local id = g.weapon.card.id
        if born[id] == nil then born[id] = g.weapon.card.rank end
        if g.weapon.card.rank ~= born[id] then
          error(tag .. " weapon rank changed")
        end
      end
      if g.phase == "fight" then
        local c = g.room[g.pending]
        if not c then error(tag .. " nil monster") end
        if math.random() < 0.1 then
          eq(act_cancel(), true, tag .. " cancel")
        else
          local use = can_weapon(c) and math.random() < 0.75
          eq(act_fight(use), true, tag .. " fight")
        end
      elseif math.random() < 0.05 then
        eq(act_forfeit(), true, tag .. " forfeit")
      elseif can_act_avoid() and math.random() < 0.25 then
        eq(act_avoid(), true, tag .. " avoid")
      else
        local opts = {}
        for i = 1, 4 do
          if g.room[i] then opts[#opts + 1] = i end
        end
        if #opts == 0 then error(tag .. " empty room") end
        eq(act_take(opts[math.random(#opts)]), true, tag .. " take")
      end
    end
    conserve(tag .. " end")
    if g.phase == "win" then
      wins = wins + 1
      if room_count() ~= 0 or #g.dungeon ~= 0 then
        error(tag .. " win leftover")
      end
      local expect = g.hp
      if g.hp == 20 and g.last_card and card_kind(g.last_card) == "potion" then
        expect = g.hp + g.last_card.rank
      end
      eq(g.score, expect, tag .. " win score")
    elseif g.phase == "dead" then
      deads = deads + 1
      local _, v = remaining_monsters()
      eq(g.penalty, v, tag .. " penalty")
      eq(g.score, g.hp - g.penalty, tag .. " dead score")
    else
      error(tag .. " phase " .. tostring(g.phase))
    end
  end
  say("fuzz games=300 wins=" .. wins .. " deads=" .. deads)
  eq(wins + deads, 300, "every game ended")
end

local function best_score_cases()
  cartmem = {}
  best = nil
  eq(consider_best(nil, 4), 4, "first score")
  eq(consider_best(4, 2), 4, "worse stays")
  eq(consider_best(4, 9), 9, "better replaces")
  eq(consider_best(-3, -1), -1, "less negative wins")
  eq(consider_best(0, -1), 0, "zero beats a loss")
  note_best(-5)
  eq(best, -5, "stores a loss")
  eq(dget(0), 1, "flag set")
  eq(dget(1), -5, "value stored")
  note_best(-8)
  eq(best, -5, "worse loss ignored")
  note_best(0)
  eq(best, 0, "zero replaces a loss")
  eq(dget(1), 0, "zero is stored")
  best = nil
  load_best()
  eq(best, 0, "loads a zero")
  note_best(12)
  eq(best, 12, "win replaces")
  best = nil
  load_best()
  eq(best, 12, "loads the saved best")
  cartmem = {}
  load_best()
  eq(best, nil, "empty cart has no best")
end

local function deck_shape()
  new_game(1)
  local n, hearts, dias, clubs, spades = 0, 0, 0, 0, 0
  local function tally(c)
    n = n + 1
    if c.suit == suit_h then hearts = hearts + 1
    elseif c.suit == suit_d then dias = dias + 1
    elseif c.suit == suit_c then clubs = clubs + 1
    else spades = spades + 1 end
    if (c.suit == suit_h or c.suit == suit_d) and c.rank > 10 then
      error("red face in the deck")
    end
  end
  for _, c in ipairs(g.dungeon) do tally(c) end
  for i = 1, 4 do tally(g.room[i]) end
  eq(n, 44, "deck")
  eq(hearts, 9, "hearts")
  eq(dias, 9, "diamonds")
  eq(clubs, 13, "clubs")
  eq(spades, 13, "spades")
end

deck_shape()
weapon_cases()
equal_does_not_break()
ace_damage()
scoring()
avoid_and_input()
best_score_cases()
fuzz()
say("ok")
