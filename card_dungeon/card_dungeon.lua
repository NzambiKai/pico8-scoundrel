-- scoundrel rules. the draw layer reads g and calls the act_* functions.
--
-- card = {suit, rank, id}
--   suit_s 0  monster (spades)     suit_h 1  potion (hearts)
--   suit_c 2  monster (clubs)      suit_d 3  weapon (diamonds)
--   rank 2-10, j 11, q 12, k 13, a 14
--
-- g.phase        "play" | "fight" | "win" | "dead"
-- scene          "title" | "howto" | "play" | "over". rules do not read this.
-- g.hp           current health. max is g.max_hp (20). can drop below 0 on the killing blow.
-- hp_show        displayed health. the draw layer eases it toward g.hp. rules do not read it.
-- g.dungeon      face-down deck. [1] is the next card drawn.
-- g.room         four slots. a slot is a card or nil. the leftover card stays in its slot.
-- g.weapon       nil, or {card, slain}. slain is the stack. the last monster is the limit.
-- g.discard
-- g.can_avoid    false after an avoid, until the next room is finished
-- g.potion_used  a second potion in this room heals nothing
-- g.must_clear   the deck could not fill 4 cards. resolve every card. no avoid.
-- g.pending      room slot of the monster you are aiming at
-- g.room_n
-- g.last         result of the last act_* call. ok, kind, phase, dealt, and kind-specific fields.
-- g.dealt        cards just drawn: {slot, card}
-- g.err          reason string when the last call was illegal
--
-- calls
--   new_game(seed, deck)     seed is optional. deck, if passed, is used as-is ([1] draws first).
--   make_card(suit, rank, id)
--   act_take(slot)           potion or weapon resolves. monster enters "fight".
--   act_fight(use_weapon)    true uses the weapon, false is barehanded.
--   act_cancel()             back out of a monster before the blow.
--   act_avoid()              only a fresh room of 4, and never two rooms in a row.
--   act_forfeit()            end the run now.
--   can_act_take(slot) can_act_fight(use_weapon) can_act_avoid()
--   can_weapon(mon) fight_damage(mon, use_weapon)
--   preview_take(slot) preview_fight(use_weapon)
--   card_kind(c) room_count()
--
-- rules worth naming
--   a weapon blocks its printed rank. you take max(0, monster - rank).
--   the slain monster is stacked on the weapon. the rank does not change.
--   next, the weapon can fight a monster whose rank is <= the last one it slew.
--   a fresh weapon (empty stack) can fight any monster.
--   if the monster is too strong, the weapon stays equipped. fight barehanded.
--   barehanded is always allowed, and it does not change the weapon or the stack.
--   equipping discards the old weapon and every monster stacked on it.
--   one potion heals per room, capped at 20. the next one in that room is discarded.
--   avoid puts slots 1..4 on the bottom of the dungeon, so slot 1 is drawn first later.
--   the run ends at 0 health. the killing blow can take health below 0.
--   giving up ends the run. face-up room cards stay.
--   a win is an empty room and an empty dungeon.

version="v0.1 beta"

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

function discard(c)
  add(g.discard, c)
end

function discard_weapon(w)
  if not w then return end
  discard(w.card)
  for c in all(w.slain) do
    discard(c)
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
  ev.dealt=g.dealt
  g.last=ev
  g.err=nil
  return true
end

function can_weapon(mon)
  if not g.weapon or not mon then return false end
  local s=g.weapon.slain
  local n=#s
  if n==0 then return true end
  return mon.rank<=s[n].rank
end

function fight_damage(mon, use_weapon)
  if use_weapon then
    return max(0, mon.rank-g.weapon.card.rank)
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
    weapon_damage=max(0, c.rank-g.weapon.card.rank)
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
  g.phase="win"
end

function die()
  g.phase="dead"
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
    dungeon={},
    room={},
    weapon=nil,
    discard={},
    can_avoid=true,
    potion_used=false,
    must_clear=false,
    pending=nil,
    room_n=0,
    last=nil,
    dealt={},
    err=nil,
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
    return succeed({kind="aim", card=c, slot=slot})
  end
  g.room[slot]=nil
  local ev
  if kind=="weapon" then
    local old=g.weapon
    if old then
      discard_weapon(old)
    end
    g.weapon={card=c, slain={}}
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
  if use_weapon then
    add(g.weapon.slain, c)
  else
    discard(c)
  end
  g.phase="play"
  after_resolve()
  return succeed({
    kind="fight",
    card=c,
    use_weapon=use_weapon and true or false,
    damage=dmg,
    slot=slot,
  })
end

function act_cancel()
  if g.phase~="fight" then return fail("cancel", "nothing to cancel") end
  g.dealt={}
  g.phase="play"
  g.pending=nil
  return succeed({kind="cancel"})
end

function act_forfeit()
  if g.phase=="win" or g.phase=="dead" then
    return fail("forfeit", "over")
  end
  g.dealt={}
  if g.phase=="fight" then
    g.pending=nil
    g.phase="play"
  end
  die()
  return succeed({kind="forfeit"})
end

-- input and presentation. this layer reads g and calls act_*.
-- anims is a queue of short steps built from g.last.
-- the rules above do not read anims. x skips the queue.
-- blip() plays one snd.* effect. the rules do not call it.
-- 0 deal  1 equip  2 drink  3 waste  4 thud  5 crunch
-- 6 whoosh  7 tick  8 ok  9 dead  10 win

snd={
  deal=0,
  equip=1,
  drink=2,
  waste=3,
  thud=4,
  crunch=5,
  whoosh=6,
  tick=7,
  ok=8,
  dead=9,
  win=10,
}

function blip(id)
  sfx(id)
end

dbg_i=1
dbg_pick=0
dbg_aim=nil
dbg_focus="cards"
dbg_btn=0
dbg_was={}
anims={}
anim_t=0
hp_show=20
hp_step=0
hp_sw=0
hp_sw_d=0
scene="play"
scene_t=0
page=1

function dbg_latch()
  for i=0,5 do
    dbg_was[i]=btn(i)
  end
end

-- x confirms. z goes back. the rules do not read these.
btn_ok=5
btn_back=4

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
      if i~=dbg_i then blip(snd.tick) end
      dbg_i=i
      return
    end
  end
end

function anim_add(s)
  add(anims, s)
end

function anim_run()
  local s=anims[1]
  anim_t+=1
  if s.k=="deal" and (anim_t-1)%3==0 then
    local i=flr((anim_t-1)/3)+1
    if i<=#s.cards then blip(snd.deal) end
  end
  if anim_t>s.d then
    deli(anims, 1)
    anim_t=0
  end
end

function anim_from(ev)
  if not ev or not ev.ok then return end
  local k=ev.kind
  if k=="equip" then
    blip(snd.equip)
    anim_add({k="slide", c=ev.card, slot=ev.slot, d=10})
  elseif k=="potion" then
    blip(ev.wasted and snd.waste or snd.drink)
    if ev.healed>0 then
      anim_add({k="pip", slot=ev.slot, n=ev.healed, a=g.hp-ev.healed, b=g.hp, d=12})
    end
  elseif k=="fight" then
    if ev.damage>0 then blip(snd.thud) end
    blip(snd.crunch)
    local dur=12
    if ev.damage==0 then dur=6 end
    anim_add({
      k="hit",
      c=ev.card,
      slot=ev.slot,
      n=-ev.damage,
      wpn=ev.use_weapon,
      a=g.hp+ev.damage,
      b=g.hp,
      d=dur,
    })
  elseif k=="avoid" then
    blip(snd.whoosh)
  end
  if ev.phase=="dead" then
    blip(snd.dead)
  elseif ev.phase=="win" then
    blip(snd.win)
  end
  if ev.dealt and #ev.dealt>0 then
    anim_add({k="deal", cards=ev.dealt, d=8+(#ev.dealt-1)*3})
  end
end

function reset_run()
  new_game()
  dbg_i=1
  dbg_pick=0
  dbg_aim=nil
  dbg_focus="cards"
  dbg_btn=0
  anims={}
  anim_t=0
  hp_snap()
  if #g.dealt>0 then
    anim_add({k="deal", cards=g.dealt, d=8+(#g.dealt-1)*3})
  end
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
      anim_from(g.last)
    end
    return
  end
  end_or_forfeit()
end

function end_or_forfeit()
  if g.phase=="win" or g.phase=="dead" then
    anims={}
    anim_t=0
    show_over()
    return
  end
  dbg_aim=nil
  act_forfeit()
  anim_from(g.last)
  if #anims==0 then show_over() end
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
  load_cleared()
  dbg_mdown=false
  go("title")
  dbg_was={}
  dbg_latch()
end

function play_update()
  if #anims>0 then
    if tapped(btn_ok) then
      anims={}
      anim_t=0
      hp_snap()
    else
      anim_run()
    end
    dbg_latch()
    return
  end
  if g.phase=="win" or g.phase=="dead" then
    show_over()
    dbg_latch()
    return
  end

  local click=mouse_click()
  local mx, my=stat(32), stat(33)
  if click and in_box(mx, my, quit_box()) then
    dbg_focus="buttons"
    dbg_btn=1
    end_or_forfeit()
    dbg_latch()
    return
  end
  if click and in_box(mx, my, skip_box()) and can_act_avoid() then
    act_avoid()
    dbg_focus="cards"
    anim_from(g.last)
    dbg_latch()
    return
  end

  -- fight owns the buttons. down must not fall through to give-up.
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
      blip(snd.tick)
    end
    if tapped(btn_ok) then
      act_fight(dbg_pick==1)
      dbg_aim=nil
      dbg_pick=0
      anim_from(g.last)
    elseif tapped(btn_back) then
      act_cancel()
      dbg_aim=nil
      dbg_pick=0
    end
    dbg_latch()
    return
  end

  if dbg_focus=="buttons" then
    if tapped(2) then
      dbg_focus="cards"
      blip(snd.tick)
    elseif tapped(0) or tapped(1) then
      dbg_btn=1-dbg_btn
      blip(snd.tick)
    elseif tapped(btn_ok) then
      press_focused_button()
    end
    dbg_latch()
    return
  end

  if tapped(3) then
    focus_buttons()
    blip(snd.tick)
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
  if tapped(btn_ok) then
    act_take(dbg_i)
    anim_from(g.last)
  end
  dbg_latch()
end

-- card art is one 8x8 sprite. 001 heal, 003 weapon, 005 monster.
-- 007 is the barehanded sword, the weapon sprite with a red slash.
bare_spr=7
fist_x=96
fist_y=64

function rank_glyph(r)
  return tostr(r)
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

slot_col=5

function draw_card_slot(x, y)
  rline(x, y, 20, 28, slot_col)
end

function draw_slots()
  for i=1,4 do
    draw_card_slot(card_x(i), 20)
  end
  draw_card_slot(2, 64)
  draw_card_slot(fist_x, fist_y)
end

-- 20x28 is 5:7, the poker-card ratio.
function draw_face(x, y, sp, label, col, border)
  rrect(x, y, 20, 28, 2)
  rectfill(x+6, y+13, x+13, y+20, 2)
  spr(sp, x+6, y+13)
  print(label, x+2, y+2, col)
  if border then
    rline(x-1, y-1, 22, 30, border)
  end
end

function draw_card(c, x, y, border, raised)
  if raised then y-=2 end
  local col=7
  local kind=card_kind(c)
  if kind=="monster" then
    col=8
  elseif kind=="potion" then
    col=11
  end
  draw_face(x, y, card_sprite(c), rank_glyph(c.rank), col, border)
end

function draw_back(x, y, w, h)
  rectfill(x, y, x+w-1, y+h-1, 1)
  rect(x, y, x+w-1, y+h-1, 12)
  rect(x+2, y+2, x+w-3, y+h-3, 12)
  draw_diamond(x+flr(w/2), y+flr(h/2), 2, 12)
end

-- the face-down dungeon with its count on the left.
function draw_deck(n, x, y)
  local ds=tostr(n)
  print(ds, x-4-#ds*4, y+5, 7)
  draw_back(x, y, 12, 16)
end

function lerp(a, b, t)
  return a+(b-a)*t
end

function in_deal(slot)
  for a=1,#anims do
    local s=anims[a]
    if s.k=="deal" then
      for i=1,#s.cards do
        if s.cards[i].slot==slot then return true end
      end
    end
  end
  return false
end

function hp_snap()
  hp_show=g.hp
  hp_step=0
  hp_sw=0
  hp_sw_d=0
end

function hp_toward()
  if hp_show==g.hp then
    hp_step=0
    return
  end
  hp_step+=1
  if hp_step<2 then return end
  hp_step=0
  if hp_show<g.hp then
    hp_show+=1
  else
    hp_show-=1
  end
end

function hp_preview()
  if g.phase=="fight" then
    local p=preview_fight(dbg_pick==1)
    if not p then return 0 end
    return -p.damage
  end
  if g.phase~="play" or dbg_focus~="cards" then return 0 end
  if in_deal(dbg_i) then return 0 end
  local p=preview_take(dbg_i)
  if not p or p.kind~="potion" then return 0 end
  return p.healed
end

function hp_swept(d, v)
  if d~=hp_sw_d then
    hp_sw_d=d
    hp_sw=0
  end
  local n=d
  if d<0 then n=min(-d, max(v, 0)) end
  if n<=0 then return 0 end
  local t=hp_sw
  hp_sw+=1
  if hp_sw>=n*3+20 then hp_sw=0 end
  local swept=flr(t/3)
  if swept>n then swept=n end
  return swept
end

function draw_hp()
  hp_toward()
  local v=hp_show
  local d=0
  if v==g.hp then d=hp_preview() end
  local lethal=d<0 and -d>=v and v>0
  local swept=0
  if d==0 or lethal then
    hp_sw=0
    hp_sw_d=0
  else
    swept=hp_swept(d, v)
  end
  local flash=lethal and scene_t%16<8
  for i=0,19 do
    local x=2+i*4
    rectfill(x, 2, x+2, 7, slot_col)
    local f=v-i
    local col=nil
    if f>=1 then
      col=8
    elseif f>0 then
      col=9
    end
    if flash and f>0 then
      col=10
    elseif d<0 and swept>0 and f>0 and i>=v-swept then
      col=10
    elseif d>0 and i>=v and i<v+swept then
      col=11
    end
    if col then
      rectfill(x, 2, x+2, 7, col)
    end
  end
  print("hp "..flr(v).."/20", 2, 9, 7)
end

function draw_mini(c, x, y)
  rectfill(x, y, x+11, y+15, 2)
  rect(x, y, x+11, y+15, 8)
  print(rank_glyph(c.rank), x+2, y+4, 8)
end

function slain_x(i)
  local n=#g.weapon.slain
  local first=max(1, n-4)
  return 28+(i-first)*9
end

function draw_slain(hide_top)
  local s=g.weapon.slain
  local n=#s
  if n==0 then return end
  local first=max(1, n-4)
  for i=first,n do
    if not (hide_top and i==n) then
      draw_mini(s[i], slain_x(i), 68)
    end
  end
end

function pal_grey()
  for i=1,15 do pal(i, 5) end
end

function draw_fist(x, y, on)
  draw_face(x, y, bare_spr, "0", 7)
  if on then
    rline(x-1, y-1, 22, 30, 10)
  end
end

function text_x(text, x, w)
  local tw=#text*4
  local lx=x+flr((w-tw)/2)
  if lx<0 then lx=0 end
  if lx+tw>128 then lx=128-tw end
  return lx
end

function draw_text_c(text, x, y, w, col)
  print(text, text_x(text, x, w), y, col)
end

function act_word(c)
  local kind=card_kind(c)
  if kind=="weapon" then return "equip",7 end
  if kind=="potion" then
    if g.potion_used then return "waste",5 end
    return "drink",11
  end
  return "attack",8
end

function draw_act_labels()
  if g.phase~="play" or dbg_focus~="cards" then return end
  local i=dbg_i
  local c=g.room[i]
  if not c or in_deal(i) then return end
  local word,col=act_word(c)
  draw_text_c(word, card_x(i), 50, 20, col)
end

function draw_weapon()
  local top=anims[1]
  if top and top.k=="slide" then return end
  if not g.weapon then return end
  local dim=false
  if g.phase=="fight" then
    dim=not can_weapon(g.room[g.pending])
  end
  local border=nil
  if g.phase=="fight" and dbg_pick==1 and not dim then
    border=10
  end
  if dim then
    pal_grey()
  end
  draw_card(g.weapon.card, 2, 64, border, false)
  pal()
  local hide=top and top.k=="hit" and top.wpn
  draw_slain(hide)
end

function draw_anims()
  local s=anims[1]
  if not s then return end
  local t=anim_t/s.d
  if t>1 then t=1 end
  if s.k=="slide" then
    draw_card(s.c, lerp(card_x(s.slot), 2, t), lerp(20, 64, t))
  elseif s.k=="deal" then
    for i=1,#s.cards do
      local u=anim_t-(i-1)*3
      if u>0 then
        local p=u/8
        if p>1 then p=1 end
        local item=s.cards[i]
        draw_card(item.card, lerp(104, card_x(item.slot), p), lerp(1, 20, p))
      end
    end
  elseif s.k=="hit" or s.k=="pip" then
    if s.k=="hit" and s.wpn and g.weapon then
      local n=#g.weapon.slain
      draw_card(s.c, lerp(card_x(s.slot), slain_x(n), t), lerp(20, 68, t))
    end
    if s.n and s.n~=0 then
      local label=tostr(s.n)
      if s.n>0 then label="+"..label end
      local col=8
      if s.n>0 then col=11 end
      print(label, card_x(s.slot)+2, 30-anim_t, col)
    end
  end
end

function play_draw()
  draw_hp()
  draw_deck(#g.dungeon, 104, 1)
  draw_slots()

  local cy=20
  for i=1,4 do
    local x=card_x(i)
    local c=g.room[i]
    if c and not in_deal(i) then
      local border=nil
      local raised=false
      if g.phase=="fight" and g.pending==i then
        border=9
        raised=true
      elseif g.phase=="play" and dbg_i==i then
        border=dbg_focus=="cards" and 10 or 5
        raised=true
      end
      draw_card(c, x, cy, border, raised)
    end
  end

  draw_weapon()
  if g.phase=="fight" then
    draw_fist(fist_x, fist_y, dbg_pick==0)
  end
  draw_act_labels()
  draw_anims()

  local mx, my=stat(32), stat(33)
  local sx, sy, sw, sh=skip_box()
  local skip_on=can_act_avoid()
  local skip_key=dbg_focus=="buttons" and dbg_btn==0
  if not skip_on then
    pal_grey()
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

-- 5x5 bits, low bit on the right. drawn at 2x.
gly={
  s={31,16,31,1,31},
  c={15,16,16,16,15},
  o={14,17,17,17,14},
  u={17,17,17,17,14},
  n={17,25,21,19,17},
  d={30,17,17,17,30},
  r={30,17,30,20,18},
  e={31,16,30,16,31},
  l={16,16,16,16,31},
  g={15,16,23,17,15},
  a={14,17,31,17,17},
  m={17,27,21,17,17},
  v={17,17,17,10,4},
  i={31,4,4,4,31},
  t={31,4,4,4,4},
  y={17,10,4,4,4},
}

ex_mon=make_card(suit_s, 8, 0)
ex_pot=make_card(suit_h, 6, 0)
ex_pot2=make_card(suit_h, 4, 0)
ex_wpn=make_card(suit_d, 10, 0)
ex_no=make_card(suit_s, 9, 0)

-- saved record of dungeons cleared. slot 0 holds the count.
cleared=0

function load_cleared()
  cartdata("nzambikai_scoundrel_clears")
  cleared=max(0, flr(dget(0)))
end

-- entering the end screen after a win counts one clear.
function show_over()
  if g.phase=="win" then
    cleared+=1
    dset(0, cleared)
  end
  go("over")
end

function go(name)
  scene=name
  scene_t=0
  if name=="title" then ver_on=false end
end

function draw_glyph(bits, x, y, col)
  for row=1,5 do
    local v=bits[row]
    for i=4,0,-1 do
      if v%2>=1 then
        rectfill(x+i*2, y+(row-1)*2, x+i*2+1, y+row*2-1, col)
      end
      v=flr(v/2)
    end
  end
end

function draw_word(s, x, y, col)
  for i=1,#s do
    local b=gly[sub(s, i, i)]
    if b then draw_glyph(b, x, y, col) end
    x+=11
  end
end

function draw_banner(s, y, col)
  local x=flr((129-#s*11)/2)
  draw_word(s, x+1, y+1, 2)
  draw_word(s, x, y, col)
end

function draw_prompts(ok, back)
  print("x/\151 "..ok, 8, 110, 7)
  print("z/\142 "..back, 8, 118, 6)
end

function draw_dots(n)
  local x0=64-n*4
  for i=1,n do
    local c=5
    if i==page then c=7 end
    local x=x0+(i-1)*8
    rectfill(x, 94, x+3, 97, c)
  end
end

ver_on=false

function title_update()
  if tapped(3) then
    ver_on=not ver_on
  end
  if tapped(btn_ok) then
    blip(snd.ok)
    reset_run()
    go("play")
  elseif tapped(btn_back) then
    blip(snd.ok)
    page=1
    go("howto")
  end
  dbg_latch()
end

function draw_fan(y0, a, b, c, d)
  local p={a, b, c, d}
  for i=1,4 do
    local y=y0+sin(scene_t/90+i/8)*2
    if i==1 or i==4 then y+=6 end
    draw_card(p[i], 16+i*16, y)
  end
end

function draw_version()
  if not ver_on then return end
  print(version, 128-#version*4, 122, 6)
end

-- trophy and count, centred under the fan.
function draw_cleared()
  local s=cleared.." clears"
  if cleared==1 then s="1 clear" end
  local x=flr((116-#s*4)/2)
  spr(20, x, 94)
  print(s, x+13, 96, 6)
end

function title_draw()
  draw_banner("scoundrel", 18, 7)
  draw_fan(54, ex_mon, ex_pot, ex_wpn, ex_no)
  draw_cleared()
  draw_prompts("start", "how to")
  draw_version()
end

-- how-to. a page is one rule: a short tip and a looping demo.
-- demo(t) draws frame t of its loop. sfx lists {frame, snd} pairs.
-- \f8 in a tip colours the words after it, as in play.
demo_len=120

ex_wpn5=make_card(suit_d, 5, 0)
ex_m6=make_card(suit_c, 6, 0)
ex_m10=make_card(suit_s, 10, 0)
room_a={ex_mon, ex_pot, ex_m6, ex_wpn5}
room_b={ex_m10, ex_pot2, ex_no, ex_wpn}

function prog(t, a, d)
  return mid(0, (t-a)/d, 1)
end

-- print centred. colour codes take no room.
function cprint(s, y)
  local w=#s
  for i=1,#s do
    if sub(s, i, i)=="\f" then w-=2 end
  end
  print(s, 64-w*2, y, 7)
end

function float(s, x, t, f, col)
  if t>=f and t<f+20 then print(s, x, 21-(t-f)/3, col) end
end

-- a small label centred on x.
function caption(s, x, y, col)
  print(s, x-#s*2, y, col or 6)
end

function mark_x(x, y, s)
  for i=0,1 do
    line(x+i, y, x+s+i, y+s, 8)
    line(x+s+i, y, x+i, y+s, 8)
  end
end

function mark_ok(x, y)
  line(x, y+3, x+2, y+5, 11)
  line(x+2, y+5, x+6, y-1, 11)
end

function move(c, x0, y0, x1, y1, t, f)
  local p=prog(t, f, 8)
  draw_card(c, lerp(x0, x1, p), lerp(y0, y1, p))
end

function deal(c, i, t, f)
  if t>=f then move(c, 104, 1, card_x(i), 20, t, f) end
end

-- the play hud bar, easing from a to b from frame f.
-- pips still to lose glow yellow. pips gained glow green.
function demo_hp(t, f, a, b)
  local v=flr(lerp(a, b, prog(t, f, abs(b-a)*2))+0.5)
  local col=10
  if b>a then col=11 end
  for i=0,19 do
    local x=2+i*4
    local c=slot_col
    if i<v then c=8 end
    if t>=f-14 and i>=min(a, b) and i<v then c=col end
    rectfill(x, 2, x+2, 7, c)
  end
  print("hp "..v.."/20", 2, 9, 7)
end

-- the monster runs into what you hold and hits for 8 minus wv.
function demo_fight(t, wv, keep)
  local dmg=8-wv
  if t<48 then
    local x=lerp(92, 36, prog(t, 30, 10))
    if t>=40 then x+=rnd(3)-1 end
    draw_card(ex_mon, x, 24)
  elseif keep then
    draw_mini(ex_mon, 46, 28)
  end
  if t>=40 then
    cprint("\f88\f7 - "..wv.." = \fa"..dmg, 64)
    float("-"..dmg, 38, t, 40, 8)
  end
  demo_hp(t, 44, 20, 20-dmg)
end

function demo_bare(t)
  draw_fist(20, 24, true)
  caption("no weapon", 30, 55)
  demo_fight(t, 0)
end

function demo_weapon(t)
  draw_card(ex_wpn5, 20, 24, 10)
  caption("weapon", 30, 55)
  demo_fight(t, 5, true)
end

-- the weapon's last kill is 8. a 6 is fine, a 10 is too strong.
function demo_limit(t)
  local on=t>=20 and t<80
  local no=t>=80
  draw_card(ex_wpn5, 4, 24, on and 10 or nil)
  draw_mini(ex_mon, 30, 28)
  if t>=20 and t%16<8 then rline(29, 27, 14, 18, 10) end
  caption("last", 36, 47)
  caption("kill", 36, 54)
  draw_card(ex_m6, 72, 24, on and 9 or nil, on)
  local x=100
  if no and t<100 then x+=rnd(3)-1 end
  draw_card(ex_m10, x, 24, no and 9 or nil, no)
  if t>=35 and on then mark_ok(79, 58) end
  if t>=95 then mark_x(106, 57, 6) end
end

function demo_potion(t)
  demo_hp(t, 40, 12, 18)
  if t<40 then
    local p=prog(t, 30, 10)
    draw_card(ex_pot, 34, lerp(24, 4, p), t>=20 and 10 or nil, t>=20)
  end
  draw_card(ex_pot2, 74, 24, t>=80 and t<90 and 10 or nil, t>=80)
  if t>=90 then mark_x(77, 32, 13) end
  float("+6", 38, t, 40, 11)
  float("+0", 78, t, 90, 6)
end

-- play 3 cards. slot 3 stays and three new cards join it.
-- each played card shows its action word, as in play.
room_used={40, 55, 999, 70}
room_act={"attack", "drink", "", "equip"}
room_col={8, 11, 0, 7}

function demo_room(t)
  local n=44
  for i=1,4 do
    local f=(i-1)*4
    local u=room_used[i]
    draw_card_slot(card_x(i), 20)
    if t>=f then n-=1 end
    if t<u then
      local b=nil
      if t>=u-10 then
        b=10
        caption(room_act[i], card_x(i)+10, 51, room_col[i])
      end
      if i==3 and t>=72 and t<95 and t%10<5 then b=10 end
      if t>=f+8 then
        draw_card(room_a[i], card_x(i), 20, b, b)
      else
        deal(room_a[i], i, t, f)
      end
    elseif i~=3 then
      local g=95+flr(i/2)*4
      if t>=g then n-=1 end
      deal(room_b[i], i, t, g)
    end
  end
  draw_deck(n, 104, 1)
  if t>=72 then caption("stays", 78, 55, 10) end
end

function demo_skip(t)
  local n=40
  for i=1,4 do
    local f=36+(i-1)*4
    local g=70+(i-1)*4
    draw_card_slot(card_x(i), 20)
    if t<f+8 then
      move(room_a[i], card_x(i), 20, 104, 1, t, f)
    else
      n+=1
    end
    if t>=g then n-=1 end
    deal(room_b[i], i, t, g)
  end
  draw_deck(n, 104, 1)
  if t>=100 then pal_grey() end
  spr(18, 60, 52)
  pal()
  if t>=24 and t<36 then rline(59, 51, 10, 10, 10) end
  if t>=100 then mark_x(59, 51, 9) end
  caption("skip", 64, 63)
end

-- the dungeon drains to its last card while you hold on.
-- the empty pile only glows. victory stays a surprise.
function demo_win(t)
  demo_hp(t, 0, 7, 7)
  local n=44-flr(44*prog(t, 5, 65))
  if n>0 then
    draw_deck(n, 58, 30)
  else
    print("0", 50, 35, 7)
    rline(58, 30, 12, 16, t%20<10 and 10 or slot_col)
  end
  caption("dungeon", 64, 50)
end

howto={
  {tip={"each room deals 4 cards.","play 3. one stays behind."}, demo=demo_room, sfx={0, snd.deal, 4, snd.deal, 8, snd.deal, 12, snd.deal, 40, snd.crunch, 55, snd.drink, 70, snd.equip, 95, snd.deal, 99, snd.deal, 103, snd.deal}},
  {tip={"no weapon? a \f8monster\f7 hits","for its full value. ouch!"}, demo=demo_bare, sfx={40, snd.thud}},
  {tip={"arm up! a weapon blocks","its value from every hit."}, demo=demo_weapon, sfx={40, snd.thud, 48, snd.crunch}},
  {tip={"each kill dulls your blade.","it can't beat anything tougher."}, demo=demo_limit, sfx={35, snd.tick, 95, snd.waste}},
  {tip={"one \fbpotion\f7 a room heals you.","the rest just spill away."}, demo=demo_potion, sfx={40, snd.drink, 90, snd.waste}},
  {tip={"too scary? skip the room,","just never two in a row."}, demo=demo_skip, sfx={36, snd.whoosh, 70, snd.deal, 74, snd.deal, 78, snd.deal, 82, snd.deal, 100, snd.waste}},
  {tip={"clear the whole dungeon","and make it out alive."}, demo=demo_win, sfx={5, snd.deal, 25, snd.deal, 45, snd.deal, 65, snd.deal}},
}

function turn(d)
  page+=d
  scene_t=0
  blip(snd.tick)
end

function howto_update()
  local n=#howto
  if tapped(btn_back) then
    if page>1 then
      turn(-1)
    else
      blip(snd.ok)
      go("title")
    end
  elseif tapped(0) and page>1 then
    turn(-1)
  elseif tapped(btn_ok) then
    if page<n then
      turn(1)
    else
      blip(snd.ok)
      reset_run()
      go("play")
    end
  elseif tapped(1) and page<n then
    turn(1)
  end
  local t=scene_t%demo_len
  local s=howto[page].sfx
  for i=1,#s,2 do
    if s[i]==t then blip(s[i+1]) end
  end
  dbg_latch()
end

function howto_draw()
  local p=howto[page]
  p.demo(scene_t%demo_len)
  for i=1,#p.tip do
    cprint(p.tip[i], 74+(i-1)*8)
  end
  draw_dots(#howto)
  local ok="next"
  if page==#howto then ok="start" end
  draw_prompts(ok, "back")
end

-- victory sparks circle under the banner. only a real win shows them.
function draw_sparks()
  for i=0,5 do
    local a=scene_t/40+i/6
    pset(64+cos(a)*22, 72+sin(a)*10, 10)
    pset(64+cos(a+0.02)*14, 72+sin(a)*6, 7)
  end
end

function over_update()
  if tapped(btn_ok) then
    reset_run()
    go("play")
  elseif tapped(btn_back) then
    go("title")
  end
  dbg_latch()
end

function over_draw()
  local won=g.phase=="win"
  local col=8
  local word="game over"
  if won then
    col=10
    word="victory"
  end
  draw_banner(word, 18, col)
  if won then
    draw_sparks()
  else
    draw_fan(54, ex_mon, ex_mon, ex_mon, ex_mon)
  end
  draw_prompts("again", "title")
end

function _update()
  scene_t+=1
  if scene=="title" then
    title_update()
  elseif scene=="howto" then
    howto_update()
  elseif scene=="over" then
    over_update()
  else
    play_update()
  end
end

function _draw()
  cls(0)
  if scene=="title" then
    title_draw()
  elseif scene=="howto" then
    howto_draw()
  elseif scene=="over" then
    over_draw()
  else
    play_draw()
  end
end
