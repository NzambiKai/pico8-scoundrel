-- scoundrel rules. the draw layer reads g and calls the act_* functions.
--
-- card = {suit, rank, id}
--   suit_s 0  monster (spades)     suit_h 1  potion (hearts)
--   suit_c 2  monster (clubs)      suit_d 3  weapon (diamonds)
--   rank 2-10, j 11, q 12, k 13, a 14
--
-- g.phase        "play" | "fight" | "win" | "dead"
-- g.hp           current health. max is g.max_hp (20). can drop below 0 on the killing blow.
-- g.score        set when the run ends
-- g.bonus        potion added to a winning score
-- g.penalty      monster value subtracted from a losing score
-- g.penalty_n    how many dungeon monsters were subtracted
-- g.dungeon      face-down deck. [1] is the next card drawn.
-- g.room         four slots. a slot is a card or nil. the leftover card stays in its slot.
-- g.weapon       nil, or {card, power}. power is the points left on the card.
-- g.discard
-- g.can_avoid    false after a run, until the next room is finished
-- g.potion_used  a second potion in this room heals nothing
-- g.must_clear   the deck could not fill 4 cards. resolve every card. no avoid.
-- g.pending      room slot of the monster you are aiming at
-- g.room_n
-- g.last_card    last card actually resolved
-- g.last         result of the last act_* call. ok, kind, phase, score, dealt, and kind-specific fields.
-- g.dealt        cards just drawn: {slot, card}
-- g.err          reason string when the last call was illegal
-- g.log          short lines for the debug table
--
-- calls
--   new_game(seed, deck)     seed is optional. deck, if passed, is used as-is ([1] draws first).
--   make_card(suit, rank, id)
--   act_take(slot)           potion or weapon resolves. monster enters "fight".
--   act_fight(use_weapon)    true uses the weapon, false is barehanded.
--   act_cancel()             back out of a monster before the blow.
--   act_avoid()              only a fresh room of 4, and never two rooms in a row.
--   can_act_take(slot) can_act_fight(use_weapon) can_act_avoid()
--   can_weapon(mon) fight_damage(mon, use_weapon)
--   preview_take(slot) preview_fight(use_weapon)
--   card_kind(c) card_label(c) rank_label(r) room_count() remaining_monsters()
--
-- rules worth naming
--   a weapon blocks its current points. you take max(0, monster - points).
--   points left are weapon - monster. the card's number becomes that value.
--   at 0 or below, the weapon is discarded and leaves your hand.
--   barehanded is always allowed, and it does not change the weapon.
--   equipping discards the old weapon.
--   one potion heals per room, capped at 20. the next one in that room is discarded.
--   avoid puts slots 1..4 on the bottom of the dungeon, so slot 1 is drawn first later.
--   the run ends at 0 health. the killing monster is discarded and is not in the penalty.
--   the penalty is the monsters still in the face-down dungeon.
--   a win scores your health. if that health is 20 and the last resolved card was a
--   potion, the potion's full rank is added on top.

suit_s=0
suit_h=1
suit_c=2
suit_d=3

function make_card(suit, rank, id)
  return {suit=suit, rank=rank, id=id or 0}
end

function card_kind(c)
  if c.suit==suit_h then return "potion" end
  if c.suit==suit_d then return "weapon" end
  return "monster"
end

function rank_label(r)
  if r<=10 then return tostr(r) end
  if r==11 then return "j" end
  if r==12 then return "q" end
  if r==13 then return "k" end
  return "a"
end

function card_label(c)
  local sn="s"
  if c.suit==suit_h then sn="h"
  elseif c.suit==suit_c then sn="c"
  elseif c.suit==suit_d then sn="d" end
  return rank_label(c.rank)..sn
end

function shuffle(t)
  for i=#t,2,-1 do
    local j=flr(rnd(i))+1
    t[i],t[j]=t[j],t[i]
  end
end

function room_count()
  local n=0
  for i=1,4 do
    if g.room[i] then n+=1 end
  end
  return n
end

function remaining_monsters()
  local n=0
  local v=0
  for c in all(g.dungeon) do
    if card_kind(c)=="monster" then
      n+=1
      v+=c.rank
    end
  end
  return n,v
end

function discard(c)
  add(g.discard, c)
end

function note(s)
  if not g.log then return end
  add(g.log, s)
  while #g.log>4 do
    deli(g.log, 1)
  end
end

function fail(kind, err)
  g.err=err
  g.last={ok=false, kind=kind, err=err}
  return false
end

function succeed(ev)
  ev.ok=true
  ev.phase=g.phase
  ev.score=g.score
  ev.dealt=g.dealt
  g.last=ev
  g.err=nil
  return true
end

function can_weapon(mon)
  if not g.weapon or not mon then return false end
  return g.weapon.power>0
end

function fight_damage(mon, use_weapon)
  if use_weapon then
    return max(0, mon.rank-g.weapon.power)
  end
  return mon.rank
end

function can_act_avoid()
  return g.phase=="play"
    and g.can_avoid
    and not g.must_clear
    and room_count()==4
end

function can_act_take(slot)
  if g.phase~="play" then return false end
  if slot<1 or slot>4 then return false end
  return g.room[slot]~=nil
end

function can_act_fight(use_weapon)
  if g.phase~="fight" then return false end
  local c=g.room[g.pending]
  if not c then return false end
  if use_weapon then return can_weapon(c) end
  return true
end

function preview_take(slot)
  if not can_act_take(slot) then return nil end
  local c=g.room[slot]
  local kind=card_kind(c)
  if kind=="potion" then
    local wasted=g.potion_used
    local healed=0
    if not wasted then
      healed=min(c.rank, g.max_hp-g.hp)
    end
    return {kind=kind, card=c, healed=healed, wasted=wasted}
  end
  if kind=="weapon" then
    return {
      kind=kind,
      card=c,
      replaces=g.weapon and g.weapon.card or nil,
    }
  end
  local weapon_damage=nil
  if can_weapon(c) then
    weapon_damage=max(0, c.rank-g.weapon.power)
  end
  return {
    kind=kind,
    card=c,
    bare_damage=c.rank,
    weapon_damage=weapon_damage,
  }
end

function preview_fight(use_weapon)
  if not can_act_fight(use_weapon) then return nil end
  local c=g.room[g.pending]
  return {
    card=c,
    use_weapon=use_weapon and true or false,
    damage=fight_damage(c, use_weapon),
  }
end

function win()
  local bonus=0
  if g.hp==20 and g.last_card and card_kind(g.last_card)=="potion" then
    bonus=g.last_card.rank
  end
  g.bonus=bonus
  g.score=g.hp+bonus
  g.phase="win"
  note("win "..tostr(g.score))
end

function die()
  local n,v=remaining_monsters()
  g.penalty_n=n
  g.penalty=v
  g.score=g.hp-v
  g.phase="dead"
  note("dead "..tostr(g.score))
end

function fill_room()
  local dealt={}
  for i=1,4 do
    if not g.room[i] and #g.dungeon>0 then
      local c=deli(g.dungeon, 1)
      g.room[i]=c
      add(dealt, {slot=i, card=c})
    end
  end
  g.dealt=dealt
  g.potion_used=false
  g.pending=nil
  local n=room_count()
  if n==0 then
    win()
    return
  end
  g.room_n+=1
  -- fewer than 4 means the deck is empty. clear what is left.
  g.must_clear=n<4
  g.phase="play"
end

function after_resolve()
  if g.hp<=0 then
    die()
    return
  end
  local n=room_count()
  if g.must_clear then
    if n==0 then win() end
    return
  end
  if n==1 then
    g.can_avoid=true
    fill_room()
  end
end

function new_game(seed, deck)
  g={
    phase="play",
    hp=20,
    max_hp=20,
    score=nil,
    bonus=0,
    penalty=0,
    penalty_n=0,
    dungeon={},
    room={},
    weapon=nil,
    discard={},
    can_avoid=true,
    potion_used=false,
    must_clear=false,
    pending=nil,
    room_n=0,
    last_card=nil,
    last=nil,
    dealt={},
    err=nil,
    log={},
  }
  if deck then
    g.dungeon=deck
  else
    if seed~=nil then srand(seed) end
    local id=0
    for rank=2,10 do
      add(g.dungeon, make_card(suit_h, rank, id)) id+=1
      add(g.dungeon, make_card(suit_d, rank, id)) id+=1
    end
    for rank=2,14 do
      add(g.dungeon, make_card(suit_c, rank, id)) id+=1
      add(g.dungeon, make_card(suit_s, rank, id)) id+=1
    end
    shuffle(g.dungeon)
  end
  fill_room()
end

function act_avoid()
  if not can_act_avoid() then return fail("avoid", "cannot avoid") end
  g.dealt={}
  local cards={}
  for i=1,4 do
    local c=g.room[i]
    if c then
      add(g.dungeon, c)
      add(cards, c)
      g.room[i]=nil
    end
  end
  g.can_avoid=false
  note("avoid")
  fill_room()
  return succeed({kind="avoid", cards=cards})
end

function act_take(slot)
  if not can_act_take(slot) then return fail("take", "cannot take") end
  g.dealt={}
  local c=g.room[slot]
  local kind=card_kind(c)
  if kind=="monster" then
    g.phase="fight"
    g.pending=slot
    note("aim "..card_label(c))
    return succeed({kind="aim", card=c, slot=slot})
  end
  g.room[slot]=nil
  g.last_card=c
  local ev
  if kind=="weapon" then
    local old=g.weapon
    if old then
      discard(old.card)
    end
    g.weapon={card=c, power=c.rank}
    note("equip "..card_label(c))
    ev={
      kind="equip",
      card=c,
      replaced=old and old.card or nil,
      slot=slot,
    }
  else
    local wasted=g.potion_used
    local healed=0
    if not wasted then
      healed=min(c.rank, g.max_hp-g.hp)
      g.hp+=healed
      g.potion_used=true
    end
    discard(c)
    if wasted then
      note("potion "..card_label(c).." wasted")
    else
      note("potion "..card_label(c).." +"..tostr(healed))
    end
    ev={
      kind="potion",
      card=c,
      healed=healed,
      wasted=wasted,
      slot=slot,
    }
  end
  after_resolve()
  return succeed(ev)
end

function act_fight(use_weapon)
  if g.phase~="fight" then return fail("fight", "not fighting") end
  local c=g.room[g.pending]
  if not c then return fail("fight", "no monster") end
  if use_weapon and not can_weapon(c) then
    return fail("fight", "weapon cannot fight")
  end
  g.dealt={}
  local dmg=fight_damage(c, use_weapon)
  local slot=g.pending
  g.hp-=dmg
  g.room[slot]=nil
  g.pending=nil
  g.last_card=c
  local left=nil
  if use_weapon then
    left=g.weapon.power-c.rank
    discard(c)
    if left>0 then
      g.weapon.power=left
      note("fight "..card_label(c).." wpn "..tostr(left))
    else
      discard(g.weapon.card)
      g.weapon=nil
      left=0
      note("fight "..card_label(c).." wpn broke")
    end
  else
    discard(c)
    note("fight "..card_label(c).." bare -"..tostr(dmg))
  end
  g.phase="play"
  after_resolve()
  return succeed({
    kind="fight",
    card=c,
    use_weapon=use_weapon and true or false,
    damage=dmg,
    left=left,
    slot=slot,
  })
end

function act_cancel()
  if g.phase~="fight" then return fail("cancel", "nothing to cancel") end
  g.dealt={}
  g.phase="play"
  g.pending=nil
  note("cancel")
  return succeed({kind="cancel"})
end

-- debug table. replace _init's cursor setup, _update, and _draw
-- when the real screens exist. the rules above do not call these.

dbg_i=1
dbg_pick=0
dbg_aim=nil
dbg_focus="cards"
dbg_btn=0
dbg_was={}

function dbg_latch()
  for i=0,5 do
    dbg_was[i]=btn(i)
  end
end

function tapped(i)
  return btn(i) and not dbg_was[i]
end

function dbg_move(dir)
  local i=dbg_i
  for step=1,4 do
    i+=dir
    if i<1 then i=4 end
    if i>4 then i=1 end
    if g.room[i] then
      dbg_i=i
      return
    end
  end
end

function dbg_preview(p)
  if p.kind=="potion" then
    if p.wasted then return "potion wasted" end
    return "heal +"..tostr(p.healed)
  end
  if p.kind=="weapon" then
    return "equip "..card_label(p.card)
  end
  local s="bare -"..tostr(p.bare_damage)
  if p.weapon_damage~=nil then
    s=s.."  wpn -"..tostr(p.weapon_damage)
  end
  return s
end

function reset_run()
  new_game()
  dbg_i=1
  dbg_pick=0
  dbg_aim=nil
  dbg_focus="cards"
  dbg_btn=0
end

function focus_buttons()
  dbg_focus="buttons"
  if can_act_avoid() then
    dbg_btn=0
  else
    dbg_btn=1
  end
end

function press_focused_button()
  if dbg_btn==0 then
    if can_act_avoid() then
      act_avoid()
      dbg_focus="cards"
    end
    return
  end
  give_up()
end

function give_up()
  if g.phase=="win" or g.phase=="dead" then
    reset_run()
    return
  end
  if g.phase=="fight" then
    g.pending=nil
    g.phase="play"
    dbg_aim=nil
  end
  die()
end

function skip_box()
  return 109,119,8,8
end

function quit_box()
  return 119,119,8,8
end

function in_box(mx, my, x, y, w, h)
  return mx>=x and my>=y and mx<x+w and my<y+h
end

function mouse_click()
  local down=band(stat(34), 1)>0
  local fire=down and not dbg_mdown
  dbg_mdown=down
  return fire
end

function _init()
  poke(0x5f2d, 1)
  dbg_mdown=false
  reset_run()
  dbg_was={}
  dbg_latch()
end

function _update()
  local click=mouse_click()
  local mx, my=stat(32), stat(33)
  if click and in_box(mx, my, quit_box()) then
    dbg_focus="buttons"
    dbg_btn=1
    give_up()
    dbg_latch()
    return
  end
  if click and in_box(mx, my, skip_box()) and can_act_avoid() then
    act_avoid()
    dbg_focus="cards"
    dbg_latch()
    return
  end

  if dbg_focus=="buttons" then
    if tapped(2) then
      dbg_focus="cards"
    elseif tapped(0) or tapped(1) then
      dbg_btn=1-dbg_btn
    elseif tapped(5) then
      if g.phase=="win" or g.phase=="dead" then
        reset_run()
      else
        press_focused_button()
      end
    elseif g.phase=="fight" and tapped(4) then
      act_cancel()
      dbg_aim=nil
      dbg_pick=0
      dbg_focus="cards"
    end
    dbg_latch()
    return
  end

  if tapped(3) then
    focus_buttons()
    dbg_latch()
    return
  end

  if g.phase=="win" or g.phase=="dead" then
    if tapped(5) then reset_run() end
    dbg_latch()
    return
  end

  if g.phase=="fight" then
    local c=g.room[g.pending]
    local can_w=can_weapon(c)
    if dbg_aim~=g.pending then
      dbg_aim=g.pending
      dbg_pick=can_w and 1 or 0
    end
    if not can_w then dbg_pick=0 end
    if can_w and (tapped(0) or tapped(1)) then
      dbg_pick=1-dbg_pick
    end
    if tapped(5) then
      act_fight(dbg_pick==1)
      dbg_aim=nil
      dbg_pick=0
    elseif tapped(4) then
      act_cancel()
      dbg_aim=nil
      dbg_pick=0
    end
    dbg_latch()
    return
  end

  if not g.room[dbg_i] then
    for i=1,4 do
      if g.room[i] then
        dbg_i=i
        break
      end
    end
  end
  if tapped(0) then dbg_move(-1) end
  if tapped(1) then dbg_move(1) end
  if tapped(5) then act_take(dbg_i) end
  dbg_latch()
end

-- card art is one 8x8 sprite. 001 heal, 003 weapon, 005 monster.

function rank_glyph(r)
  if r<=10 then return tostr(r) end
  if r==11 then return "j" end
  if r==12 then return "q" end
  if r==13 then return "k" end
  return "a"
end

function draw_diamond(x, y, r, col)
  for i=-r,r do
    local w=r-abs(i)
    line(x-w, y+i, x+w, y+i, col)
  end
end

function card_sprite(c)
  local kind=card_kind(c)
  if kind=="potion" then return 1 end
  if kind=="weapon" then return 3 end
  return 5
end

function rrect(x, y, w, h, col)
  rectfill(x+2, y, x+w-3, y, col)
  rectfill(x+1, y+1, x+w-2, y+1, col)
  rectfill(x, y+2, x+w-1, y+h-3, col)
  rectfill(x+1, y+h-2, x+w-2, y+h-2, col)
  rectfill(x+2, y+h-1, x+w-3, y+h-1, col)
end

function rline(x, y, w, h, col)
  line(x+2, y, x+w-3, y, col)
  pset(x+1, y+1, col)
  pset(x+w-2, y+1, col)
  line(x, y+2, x, y+h-3, col)
  line(x+w-1, y+2, x+w-1, y+h-3, col)
  pset(x+1, y+h-2, col)
  pset(x+w-2, y+h-2, col)
  line(x+2, y+h-1, x+w-3, y+h-1, col)
end

function card_x(i)
  return 12+(i-1)*28
end

function draw_card_slot(x, y)
  rline(x, y, 20, 28, 5)
end

function draw_card(c, x, y, border, raised, value)
  if raised then y-=2 end
  local n=c.rank
  if value~=nil then n=value end
  -- 20x28 is 5:7, the poker-card ratio
  rrect(x, y, 20, 28, 2)
  rectfill(x+6, y+13, x+13, y+20, 2)
  spr(card_sprite(c), x+6, y+13)
  local label=rank_glyph(n)
  local col=7
  local kind=card_kind(c)
  if kind=="monster" then
    label="-"..tostr(n)
    col=8
  elseif kind=="potion" then
    label="+"..tostr(n)
    col=11
  end
  print(label, x+2, y+2, col)
  if raised then
    rline(x-1, y-1, 22, 30, border)
  end
end

function draw_back(x, y, w, h)
  rectfill(x, y, x+w-1, y+h-1, 1)
  rect(x, y, x+w-1, y+h-1, 12)
  rect(x+2, y+2, x+w-3, y+h-3, 12)
  draw_diamond(x+flr(w/2), y+flr(h/2), 2, 12)
end

function _draw()
  cls(0)
  print("hp "..g.hp.."/"..g.max_hp, 2, 4, 8)
  print("rm "..g.room_n, 52, 4, 6)
  local ds=tostr(#g.dungeon)
  print(ds, 100-#ds*4, 6, 7)
  draw_back(104, 1, 12, 16)

  local cy=20
  for i=1,4 do
    local x=card_x(i)
    local c=g.room[i]
    if c then
      local border=1
      local raised=false
      if g.phase=="fight" and g.pending==i then
        border=9
        raised=true
      elseif g.phase=="play" and dbg_i==i then
        border=dbg_focus=="cards" and 10 or 5
        raised=true
      end
      draw_card(c, x, cy, border, raised)
    else
      draw_card_slot(x, cy)
    end
  end

  if g.phase=="fight" then
    local c=g.room[g.pending]
    local bare=c.rank
    local using=dbg_pick==1
    local can_w=can_weapon(c)
    local wpn_col=using and 7 or 6
    local bare_col=(not using) and 7 or 6
    local wtxt="wpn can't"
    if can_w then
      local wd=fight_damage(c, true)
      wtxt=(using and ">" or " ").."wpn -"..wd
      if using then wtxt=wtxt.." hp"..(g.hp-wd) end
    end
    local btxt=((not using) and ">" or " ").."bare -"..bare
    if not using then btxt=btxt.." hp"..(g.hp-bare) end
    print(wtxt, 2, 50, can_w and wpn_col or 5)
    print(btxt, 64, 50, bare_col)
    print("x strike  <> swap  o back", 2, 56, 6)
  elseif g.phase=="play" then
    local c=g.room[dbg_i]
    if c then
      local title="ATTACK"
      local tcol=7
      local kind=card_kind(c)
      if kind=="potion" then
        if g.potion_used then
          title="DISCARD"
          tcol=8
        else
          title="DRINK"
        end
      elseif kind=="weapon" then
        title="EQUIP"
      end
      local tx=card_x(dbg_i)
      tx+=flr((20-#title*4)/2)
      print(title, tx, 50, tcol)
    end
  end

  if g.weapon then
    local wb=10
    local shown=g.weapon.power
    if g.phase=="fight" and dbg_pick==1 then
      local mc=g.room[g.pending]
      if mc then
        wb=9
        shown=max(0, g.weapon.power-mc.rank)
      end
    end
    draw_card(g.weapon.card, 2, 64, wb, false, shown)
  else
    draw_card_slot(2, 64)
  end

  if g.phase=="play" or g.phase=="fight" then
    local log_y=96
    local start=#g.log-1
    if start<1 then start=1 end
    for i=start,#g.log do
      print(g.log[i], 2, log_y, 5)
      log_y+=6
    end
  end

  if g.phase=="win" then
    local s="escaped "..g.score
    if g.bonus>0 then s=s.."  potion +"..g.bonus end
    print(s, 2, 104, 11)
  elseif g.phase=="dead" then
    print("died "..g.score.."  pen "..g.penalty, 2, 104, 8)
  end

  local mx, my=stat(32), stat(33)
  local sx, sy, sw, sh=skip_box()
  local skip_on=can_act_avoid()
  local skip_key=dbg_focus=="buttons" and dbg_btn==0
  if not skip_on then
    for i=1,15 do pal(i, 5) end
  end
  spr(18, sx, sy)
  pal()
  if skip_key or (skip_on and in_box(mx, my, sx, sy, sw, sh)) then
    rline(sx-1, sy-1, sw+2, sh+2, 10)
  end

  local qx, qy, qw, qh=quit_box()
  local quit_key=dbg_focus=="buttons" and dbg_btn==1
  spr(19, qx, qy)
  if quit_key or in_box(mx, my, qx, qy, qw, qh) then
    rline(qx-1, qy-1, qw+2, qh+2, 10)
  end
end
