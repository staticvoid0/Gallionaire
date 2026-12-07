--[[ 
Copyright © 2025, Staticvoid
All rights reserved.
Redistribution and use in source and binary forms, without
modification, is permitted provided that the following conditions are met:
    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of Gallionaire nor the
      name of its author may be used to endorse or promote products
      derived from this software without specific prior written permission.
THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL Staticvoid BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
**THANKS AND CREDIT TO SETH VAN HEULEN FOR THE NPC DATA



]] --[[
    Gallimaufry Tracker addon for Windower 4
    Tracks gallimaufry earned in Sortie per instance, record per instance and total held and displays it on screen
    with messages and sound effects at gallimaufry thresholds; Tracks and displays Ruspix plate and shiny plate timers. Shows the status of
	temp-items within sortie such as shards, metals, fragments and the seal. Opens doors by targetting them (No need to drop invisible) with 
	an option to toggle auto-open when approaching the doors. Tracks NPCs within Sortie and displays their location. Displays an Absorb-TP readout 
	when fighting Aminon detailing Absorb-TP spells cast along with Aminon's estimated TP which is attached to a learning algorith that auto-adjusts TP feed from 3 sources - 
    Physical, Magical and Tank taking damage. Shows "Gallionaire" in blue ordinarily, but displays it in green while in a sortie zone or sortie staging zone and all 
	6 party members are within 15 yalms, providing an indicator for when it is safe to pull bosses without having to count 6 players.
    More to come!
]] 


_addon.name = 'Gallionaire'
_addon.author = 'Staticvoid'
_addon.version = '2.7.1'
_addon.commands = {'Gallionaire', 'ga'}

require('tables')

require('chat')

require('logger')

require('functions')

require('strings')

require('luau')

packets = require('packets')

config = require('config')

res = require('resources')

local texts = require('texts')

bit = require('bit')

require('pack')

local player_name = windower.ffxi.get_info().logged_in and windower.ffxi.get_player().name
local addon_path = windower.addon_path
local screen_w = windower.get_windower_settings().ui_x_res
local screen_h = windower.get_windower_settings().ui_y_res
local interaction_delay = 0
local player_total = 0
local last_update_time = 0
local update_interval = 5
local initial_delay = 30
local refresh_interval = 60
local manual_time_checker = 0
local ruspix_updatinator = os.clock()
local current_character = nil
local frame_count = 0
local npc_status = {}
local defaults = {}
local last = {}
local doors = S{}
local thresholds = {10000, 20000, 30000, 40000, 50000, 60000}
local last_threshold = 0
local zone_in_amount = nil
local last_zone_time = nil
local last_yellow_warning = 0
local last_cure = 0
local last_display_text = nil
local floor_detectionator = nil
local oh_notifier = {}
local absorb_counts = {}
local flags = {}
local plates = {}
plates.shiny = {}
plates.shiny.start_time = 153223
plates.shiny.duration = 20 * 60 * 60
plates.shiny.cooldown_seconds = 20 * 60 * 60
plates.shiny.grabbed_shiny_plate = true
plates.ruspix = {}
plates.ruspix.accumulation_rate = 5
plates.ruspix.start_time = 0
plates.ruspix.manually_entered = 0
plates.ruspix.accumulated_time = 0
flags.entered_sortie = true
flags.entered_sortie_now = false
flags.zoning = false
flags.in_sortie_zone = false
flags.polling_zone = false
flags.in_leafalia = false
flags.in_silverknife = false
flags.upgraded_weapon = false
flags.npc_data_ready = false
-- Display settings
local defaultoids = {
    pos = {
        x = screen_w / 5,
        y = screen_h / 10000
    },
    bg = {
        alpha = 150,
        red = 0,
        green = 0,
        blue = 40
    },
    text = {
        size = 10,
        font = 'Comic Sans MS',
        red = 255,
        green = 255,
        blue = 255,
        alpha = 255,
        stroke = {
            alpha = 255,
            red = 15,
            green = 15,
            blue = 15,
            width = 2,
            padding = 1
        }
    },
	padding = 1,
    galli_message_id = 40006,
    gallimaufry_record = 0,
    carryOverGalli = 0,
    magic_feed = 59.0,
    physical_feed = 74.82,
    tank_feed = 60,
    absorb_samples = 0,
	plates = {
	shiny = {
    start_time = 0,
	},
	ruspix = {
	accumulated_time = 0,
	start_time = 0,
	},
},
    auto_cure = true,
	toggle_sound = true,
	Auto = true,
    Range = 10,   
}
local settings = config.load('data/settings_' .. player_name .. '.xml',defaultoids)
if settings.galli_message_id <= 40005 then
    settings.galli_message_id = 40006
    config.save(settings)
end
local last_absorb_time = nil
local galli_message_id = settings.galli_message_id or 40004
local gallimaufry_record = settings.gallimaufry_record
-- UI elements
local display = texts.new('', settings, settings)

local sortie_display = texts.new(config.load{
	pos = {
        x = math.floor(screen_w / 1.1199),
        y = math.floor(screen_h / 5),
    },
    bg = {
        alpha = 125,
        red = 0,
        green = 0,
        blue = 40
    },
    flags = {
        bold = true,
    },
    text = {
        size = 9,
        font = 'Comic Sans MS',
        red = 190,
        green = 210,
        blue = 253,
        alpha = 255,
        stroke = {
            alpha = 255,
            red = 15,
            green = 15,
            blue = 15,
            width = 3,
            padding = 2
        }
    },
})

local aminon_display = texts.new(config.load('data/absorb_settings.xml', {
	pos = {
        x = math.floor(screen_w / 8),
        y = math.floor(screen_h / 6),
    },
	bg = {
        alpha = 125,
        red = 0,
        green = 0,
        blue = 40
    },
    text = {size = 12, font = 'Consolas', stroke = {alpha = 255,width = 3,padding = 2
        }},
}))

local sound_paths = {
    outstanding = addon_path .. 'data/waves/30.wav',
    a_minor = addon_path .. 'data/waves/a_minor.wav',
	loading = addon_path .. 'data/waves/load.wav',
	notify = addon_path .. 'data/waves/notify.wav',
	warning = addon_path .. 'data/waves/warning.wav',
    bruh = addon_path .. 'data/waves/bruh.wav',
    fahh = addon_path .. 'data/waves/fahh.wav',
    extrafeed = addon_path .. 'data/waves/extrafeed.wav',
    absorbfail = addon_path .. 'data/waves/absorbfail.wav',
    doubleding = addon_path .. 'data/waves/doubleding.wav',
}
   --   NM and bitzer machinery
------------------------------------------------------------------------
local map_location = {
    [0] = {
        ['(A-1)'] = {
            B = 'Ele.Rm.',
            G = 'Vamp.Rm.',
        },
    },
    [1] = {
        ['(F-6)'] = 'Gadget #A',
        ['(F-7)'] = '#A boss',
        ['(G-7)'] = '#A boss',
        ['(H-7)'] = 'NW Dev. #A',
        ['(I-7)'] = 'NW Dev. #A',
        ['(J-7)'] = 'NW Dev. #A',
        ['(K-7)'] = 'NW Dev. #A',
        ['(F-8)'] = '#A boss',
        ['(G-8)'] = '#A boss',
        ['(H-8)'] = 'NW Dev. #A',
        ['(I-8)'] = 'NW Dev. #A',
        ['(J-8)'] = 'NW Dev. #A',
        ['(F-9)'] = '#A boss',
        ['(G-9)'] = '#A boss',
        ['(I-9)'] = 'NW Dev. #A',
        ['(J-9)'] = 'NW Dev. #A',
    },
    [2] = {
        ['(F-6)'] = 'N Dev. #A',
        ['(G-6)'] = 'N Dev. #A',
        ['(H-6)'] = 'N Dev. #A',
        ['(I-6)'] = 'N Dev. #A',
        ['(F-7)'] = 'N Dev. #A',
        ['(G-7)'] = 'N Dev. #A',
        ['(H-7)'] = 'NE Dev. #A',
        ['(I-7)'] = 'NE Dev. #A',
        ['(J-7)'] = 'NE Dev. #A',
        ['(G-8)'] = 'NE Dev. #A',
        ['(H-8)'] = 'NE Dev. #A',
        ['(I-8)'] = 'NE Dev. #A',
        ['(J-8)'] = 'NE Dev. #A',
        ['(F-9)'] = 'Dev. #A',
        ['(G-9)'] = 'NE Dev. #A',
        ['(H-9)'] = 'NE Dev. #A',
        ['(F-10)'] = 'Dev. #A',
        ['(G-10)'] = 'Dev. #A',
        ['(H-10)'] = 'Dev. #A',
    },
    [3] = {
        ['(I-5)'] = '#B boss',
        ['(J-5)'] = '#B boss',
        ['(G-6)'] = '#B boss',
        ['(H-6)'] = '#B boss',
        ['(I-6)'] = '#B boss',
        ['(G-7)'] = '#B boss',
        ['(H-7)'] = '#B boss',
        ['(I-7)'] = '#B boss',
        ['(H-8)'] = 'Far NE Dev. #B',
        ['(I-8)'] = 'Far NE Dev. #B',
        ['(E-9)'] = 'NE Dev. #B',
        ['(G-9)'] = 'NE Dev. #B',
        ['(H-9)'] = 'Far NE Dev. #B',
        ['(I-9)'] = 'Far NE Dev. #B',
        ['(E-10)'] = 'NE Dev. #B',
        ['(F-10)'] = 'NE Dev. #B',
        ['(G-10)'] = 'NE Dev. #B',
        ['(H-10)'] = 'NE Dev. #B',
        ['(I-10)'] = 'Far NE Dev. #B',
    },
    [4] = {
        ['(G-5)'] = 'N Start Dev.',
        ['(H-5)'] = 'N Start Dev.',
        ['(I-5)'] = 'N Start Dev.',
        ['(G-6)'] = 'N Start Dev.',
        ['(H-6)'] = 'N Start Dev.',
        ['(I-6)'] = 'N Start Dev.',
        ['(F-7)'] = 'Start Dev.',
        ['(G-7)'] = 'Start Dev.',
        ['(H-7)'] = 'Start Dev.',
        ['(I-7)'] = 'Start Dev.',
        ['(F-8)'] = 'Start Dev.',
        ['(G-8)'] = 'Start Dev.',
        ['(H-8)'] = 'Start Dev.',
        ['(I-8)'] = 'Start Dev.',
        ['(G-9)'] = 'S Start Dev.',
        ['(H-9)'] = 'S Start Dev.',
        ['(G-10)'] = 'S Start Dev.',
        ['(H-10)'] = 'S Start Dev.',
    },
    [5] = {
        ['(I-5)'] = 'NW Dev. #A',
        ['(G-6)'] = 'NW Dev. #A',
        ['(H-6)'] = 'NW Dev. #A',
        ['(I-6)'] = 'NW Dev. #A',
        ['(H-7)'] = 'NW Dev. #A',
        ['(I-7)'] = 'NW Dev. #A',
        ['(F-8)'] = 'NW Dev. #D',
        ['(G-8)'] = 'NW Dev. #D',
        ['(H-8)'] = 'NW Dev. #D',
        ['(F-9)'] = 'NW Dev. #D',
        ['(G-9)'] = 'NW Dev. #D',
        ['(H-9)'] = 'Dev. #D',
        ['(G-10)'] = 'Dev. #D',
        ['(H-10)'] = 'Dev. #D',
    },
    [6] = {
        ['(G-6)'] = 'SE Dev. #B',
        ['(H-6)'] = 'SE Dev. #B',
        ['(I-6)'] = 'SE Dev. #B',
        ['(G-7)'] = 'SE Dev. #B',
        ['(H-7)'] = 'SE Dev. #B',
        ['(I-7)'] = 'SE Dev. #B',
        ['(J-7)'] = '#C boss',
        ['(F-8)'] = 'Far SE Dev. #C',
        ['(G-8)'] = 'Far SE Dev. #C',
        ['(H-8)'] = '#C boss',
        ['(I-8)'] = '#C boss',
        ['(J-8)'] = '#C boss',
        ['(E-9)'] = 'Far SE Dev. #C',
        ['(F-9)'] = 'Far SE Dev. #C',
        ['(G-9)'] = 'Far SE Dev. #C',
        ['(H-9)'] = 'Far SE Dev. #C',
        ['(I-9)'] = '#C boss',
        ['(J-9)'] = '#C boss',
        ['(E-10)'] = 'Far SE Dev. #C',
        ['(F-10)'] = 'Far SE Dev. #C',
        ['(G-10)'] = 'Far SE Dev. #C',
        ['(H-10)'] = 'Far SE Dev. #C',
        ['(I-10)'] = '#C boss',
        ['(J-10)'] = '#C boss',
    },
    [7] = {
        ['(G-6)'] = '#D boss',
        ['(H-6)'] = '#D boss',
        ['(G-7)'] = '#D boss',
        ['(H-7)'] = '#D boss',
        ['(I-7)'] = '#D boss',
        ['(G-8)'] = '#D boss',
        ['(H-8)'] = '#D boss',
        ['(I-8)'] = '#D boss',
        ['(G-9)'] = '#D boss',
        ['(H-9)'] = '#D boss',
        ['(I-9)'] = '#D boss',
    },
    [8] = {
        ['(F-5)'] = 'SW Dev. #D',
        ['(G-5)'] = 'SW Dev. #D',
        ['(F-6)'] = 'SW Dev. #D',
        ['(G-6)'] = 'SW Dev. #D',
        ['(H-6)'] = 'SW Dev. #D',
        ['(F-7)'] = 'SW Dev. #D',
        ['(H-7)'] = 'SW Dev. #C',
        ['(I-7)'] = 'SW Dev. #C',
        ['(G-8)'] = 'SW Dev. #C',
        ['(H-8)'] = 'SW Dev. #C',
        ['(I-8)'] = 'SW Dev. #C',
        ['(G-9)'] = 'SW Dev. #C',
        ['(H-9)'] = 'SW Dev. #C',
        ['(I-9)'] = 'S Dev. #C',
        ['(J-9)'] = 'S Dev. #C',
        ['(G-10)'] = 'SW Dev. #C',
        ['(H-10)'] = 'SW Dev. #C',
        ['(I-10)'] = 'S Dev. #C',
        ['(J-10)'] = 'S Dev. #C',
    },
    [9] = {
        ['(G-6)'] = 'Dev. #B',
        ['(H-6)'] = 'Dev. #B',
        ['(F-7)'] = 'Dev. #C',
        ['(G-7)'] = 'SE Dev. #B',
        ['(H-7)'] = 'SE Dev. #B',
        ['(I-7)'] = 'SE Dev. #B',
        ['(J-7)'] = 'SE Dev. #B',
        ['(F-8)'] = 'Dev. #C',
        ['(G-8)'] = 'SE Dev. #C',
        ['(H-8)'] = 'SE Dev. #C',
        ['(I-8)'] = 'SE Dev. #B',
        ['(F-9)'] = 'SE Dev. #C',
        ['(G-9)'] = 'SE Dev. #C',
        ['(H-9)'] = 'SE Dev. #C',
        ['(F-10)'] = 'SE Dev. #C',
        ['(G-10)'] = 'SE Dev. #C',
        ['(H-10)'] = 'SE Dev. #C',
    },
    [10] = {
        ['(F-6)'] = 'Gadget #E',
        ['(G-6)'] = 'Gadget #E',
        ['(F-7)'] = '#E boss, NW',
        ['(G-7)'] = '#E boss, NE',
        ['(H-7)'] = 'Split-rm, 1st 1/2',
        ['(I-7)'] = 'Split-rm, 1st 1/2',
        ['(J-7)'] = 'Start rm',
        ['(F-8)'] = '#E boss, SW',
        ['(G-8)'] = '#E boss, SE',
        ['(H-8)'] = 'Split-rm',
        ['(I-8)'] = 'Split-rm',
        ['(J-8)'] = 'Start rm',
        ['(K-8)'] = 'Start rm',
        ['(F-9)'] = 'Big flan rm',
        ['(G-9)'] = 'Big flan rm',
        ['(J-9)'] = 'Start rm',
        ['(E-10)'] = 'Big flan rm',
        ['(F-10)'] = 'Big flan rm',
        ['(G-10)'] = 'Big flan rm',
    },
    [11] = {
        ['(F-7)'] = 'Far, NW',
        ['(G-7)'] = 'Far, N',
        ['(H-7)'] = 'Far, NE',
        ['(F-8)'] = 'Far, SW',
        ['(G-8)'] = 'Far, S',
        ['(H-8)'] = 'Far, SE',
        ['(I-8)'] = 'Big pixie rm',
        ['(J-8)'] = 'Big pixie rm',
    },
    [12] = {
        ['(F-7)'] = '#F boss, NW',
        ['(G-7)'] = '#F boss, N',
        ['(H-7)'] = '#F boss, NE',
        ['(I-7)'] = 'Gadget #F',
        ['(F-8)'] = '#F boss, SW',
        ['(G-8)'] = '#F boss, S',
        ['(H-8)'] = '#F boss, SE',
        ['(I-8)'] = 'OffPath, N',
        ['(J-8)'] = 'OffPath, NE',
        ['(F-9)'] = 'Split-rm 2nd 1/2',
        ['(G-9)'] = 'Split-rm',
        ['(H-9)'] = 'OffPath, SW',
        ['(I-9)'] = 'OffPath, S',
        ['(J-9)'] = 'OffPath, SE',
    },
    [13] = {
        ['(I-6)'] = 'Start rm',
        ['(H-7)'] = 'Start rm',
        ['(I-7)'] = 'Start rm',
        ['(J-7)'] = 'Start rm',
        ['(F-8)'] = 'OffPath, NW',
        ['(G-8)'] = 'OffPath, NE',
        ['(H-8)'] = 'Split-rm, 1st 1/2',
        ['(I-8)'] = 'Split-rm',
        ['(F-9)'] = 'OffPath, W',
        ['(G-9)'] = 'OffPath, E',
        ['(H-9)'] = 'Split-rm, 1st 1/2',
        ['(I-9)'] = 'Split-rm',
        ['(F-10)'] = 'OffPath, SW',
        ['(G-10)'] = 'OffPath, SE',
    },
    [14] = {
        ['(I-6)'] = 'Start rm',
        ['(H-7)'] = 'Start rm',
        ['(I-7)'] = 'Start rm',
        ['(J-7)'] = 'Start rm',
        ['(G-8)'] = 'Start rm',
        ['(H-8)'] = 'Start rm',
        ['(I-8)'] = 'Start rm',
        ['(F-9)'] = 'Start rm',
        ['(G-9)'] = 'Start rm',
        ['(H-9)'] = 'Split-rm',
        ['(I-9)'] = 'Split-rm',
        ['(J-9)'] = 'Split-rm',
        ['(G-10)'] = 'Start rm',
        ['(H-10)'] = 'Split-rm, 1st 1/2',
        ['(I-10)'] = 'Split-rm, 1st 1/2',
    },
    [15] = {
        ['(F-7)'] = '#H boss, NW',
        ['(G-7)'] = '#H boss, NE',
        ['(F-8)'] = '#H boss, W',
        ['(G-8)'] = '#H boss, SE',
        ['(H-8)'] = 'Big fomor rm',
        ['(I-8)'] = 'Big fomor rm',
        ['(J-8)'] = 'Far, NW',
        ['(K-8)'] = 'Far, NE',
        ['(F-9)'] = '#H boss, SW',
        ['(G-9)'] = '#H boss, SE',
        ['(H-9)'] = 'Big fomor rm',
        ['(I-9)'] = 'Big fomor rm',
        ['(J-9)'] = 'Far, SW',
        ['(K-9)'] = 'Far, SE',
    },
    [16] = {
        ['(G-7)'] = '#G boss, NW',
        ['(H-7)'] = '#G boss, N',
        ['(I-7)'] = '#G boss, NE',
        ['(G-8)'] = '#G boss, SW',
        ['(H-8)'] = '#G boss, S',
        ['(I-8)'] = '#G boss, SE',
    },
}

local tracked_zone = {
    [133] = "Outer Ra'Kaznar [U2]",
    [189] = "Outer Ra'Kaznar [U3]",
    [275] = "Outer Ra'Kaznar [U1]",
}

local tracked_npc = {
    [0x0090] = 'Obdella',
    [0x00df] = 'Porxie',
    [0x011d] = 'Bhoot',
    [0x0175] = 'Deleterious',
    [0x01ab] = 'Botulus',
    [0x01f2] = 'Ixion',
    [0x0228] = 'Naraka',
    [0x026e] = 'Tulittia',
    [0x0345] = 'Bitzer #E',
    [0x0346] = 'Bitzer #F',
    [0x0347] = 'Bitzer #G',
    [0x0348] = 'Bitzer #H',
}

local sectors = {
    {name='A',npcs={0x0090}},
    {name='B',npcs={0x00df}},
    {name='C',npcs={0x011d}},
    {name='D',npcs={0x0175}},
    {name='E',npcs={0x01ab,0x0345}},
    {name='F',npcs={0x01f2,0x0346}},
    {name='G',npcs={0x0228,0x0347}},
    {name='H',npcs={0x026e,0x0348}},
}
local sector_lookup = {
    [1010] = 'E',
    [1011] = 'F',
    [1012] = 'G',
    [1013] = 'H',
    [1014] = 'Upstairs',
    [1015] = 'Upstairs',
    [1016] = 'Upstairs',
    [1017] = 'Upstairs',
}

local npc_sector = {}
for _, sector in ipairs(sectors) do
    for _, index in ipairs(sector.npcs) do
        npc_sector[index] = sector.name
    end
end

function initialization()
    start_up = true
    initial_checkthrough = false
    previous_gallimaufry = 0
    earned_gallimaufry = 0
    newly_earned_gallimaufry = 0
    coroutine.schedule(induct_data, 0.5)
end

function induct_data()
    if not windower.ffxi.get_info().logged_in then
        return
    end
    local packet = packets.new('outgoing', 0x115, {})
    packets.inject(packet)
end

initialization()

windower.register_event('incoming chunk', function(id, org, modi, is_injected, is_blocked)
    local player = windower.ffxi.get_player()
    if is_injected or id ~= 0x118 then
        return
    end
    local current_time = os.clock()
    if current_time - last_update_time < update_interval then
        return
    end

    local p = packets.parse('incoming', org)
    local new_gallimaufry = p["Gallimaufry"]

    if start_up then
        previous_gallimaufry = new_gallimaufry
        start_up = false
    elseif new_gallimaufry ~= previous_gallimaufry then
       if player and player.name == current_character then 
		    earned_gallimaufry = earned_gallimaufry + (new_gallimaufry - previous_gallimaufry)
       else
            earned_gallimaufry = 0
	   end
        previous_gallimaufry = new_gallimaufry
        update_display()
    end
    last_update_time = current_time
end)

windower.register_event('incoming chunk', function(id, data)
    if flags.in_sortie_zone then
        -- Parse the packet to log relevant information
        local packet = packets.parse('incoming', data)
        if id == 0x02A and not injected then
            if initial_checkthrough == true and not galli_message_id then
                induct_data()
            end
            -- Only process if Param 1 and Param 2 exist
            if packet['Param 2'] and packet['Param 1'] then
                if galli_message_id and packet['Message ID'] == galli_message_id and previous_gallimaufry ~= packet['Param 2'] then
						if zone_in_amount then
							previous_gallimaufry = packet['Param 2']
							earned_gallimaufry = packet['Param 2'] - zone_in_amount
						else
							zone_in_amount = previous_gallimaufry
							previous_gallimaufry = packet['Param 2']
							earned_gallimaufry = packet['Param 2'] - zone_in_amount
						end
                        if packet['Param 1'] == 30000 then
                            aminon_display:hide()
                            last_absorb_time = nil
                        end
				elseif galli_message_id and packet['Message ID'] ~= galli_message_id and packet['Param 2'] == previous_gallimaufry + packet['Param 1'] then
					-- This should indicate SE has added something to the currency 2 menu and we'll need to grab the new Message ID dynamically until this addon receives an update.
					galli_message_id = packet['Message ID']
                    settings.galli_message_id = galli_message_id
                    config.save(settings)
                elseif not galli_message_id then

                    if packet['Param 2'] == previous_gallimaufry + packet['Param 1'] then
                        galli_message_id = packet['Message ID'] -- Store the dynamic message ID
                    else
                        initial_checkthrough = true
                    end
                end
                update_display()
            end
        end
    elseif flags.in_silverknife then
        if id == 0x034 then
            flags.upgraded_weapon = true
            --induct_data()
        end
    end
---------------------------------------------------------------------------
end)
windower.register_event('incoming chunk', function(id, original)
    if not tracked_zone[windower.ffxi.get_info().zone] then return end
    if id == 0x00E then
        local index = original:unpack('H', 9)
        if not tracked_npc[index] then return end
        local mask = original:byte(11)
        if bit.band(mask, 1) == 1 then
            local x, z, y = original:unpack('fff', 13)
            npc_status[index] = npc_status[index] or {}
            npc_status[index].map = windower.ffxi.get_map_data(x, y, z)
            npc_status[index].position = windower.ffxi.get_position(x, y, z)
            npc_status[index].x = x
            npc_status[index].y = y
            npc_status[index].z = z
        end
        if bit.band(mask, 4) == 4 then
            npc_status[index] = npc_status[index] or {}
            npc_status[index].hidden = bit.band(original:byte(33), 6) ~=0
            npc_status[index].dead = original:byte(32) > 1
        end
        if not flags.npc_data_ready then
            flags.npc_data_ready = true
        end
        update_sortie_display()
        if npc_status[index] and npc_status[index].wait_ping then
            npc_status[index].wait_ping = nil
            return true
        end
    end
    if id == 0x065 then
        next_refresh = 0
    end
end)
function display_message(earned_gallimaufry)
    if earned_gallimaufry >= 78000 and last_threshold < 78000 then
        windower.add_to_chat(207, "Aminon: Outstanding!")
        last_threshold = 78000
        aminon_display:hide()
        if toggle_sound then
            windower.play_sound(sound_paths.outstanding)
        end
    elseif earned_gallimaufry >= 50000 and last_threshold < 50000 then
        windower.add_to_chat(207, "Aminon: Impressive!")
        last_threshold = 50000
        if toggle_sound then
            windower.play_sound(sound_paths.a_minor)
        end
    end
end

update_doors = function()
    local mobs = windower.ffxi.get_mob_array()
    doors:clear()
    for index, mob in pairs(mobs) do
        if mob.spawn_type == 34 and mob.distance < 2500 then
            doors:add(index)
        end
    end
end:cond(function()
    return settings.Auto
end)

update_doors()

exceptions = S{
    17097337,
}

check_door = function(door)
	return door
        and door.spawn_type == 34
        and door.distance < settings.Range^2
        and (not last[door.index] or os.time() - last[door.index] > 7)
        and door.name:byte() ~= 95
        and door.name ~= 'Furniture'
        and not exceptions:contains(door.id)
		and door.status == 9
end

-- Function to interpolate between colors
local function interpolate_color(start_color, end_color, fraction)
    local red = start_color.red + (end_color.red - start_color.red) * fraction
    local green = start_color.green + (end_color.green - start_color.green) * fraction
    local blue = start_color.blue + (end_color.blue - start_color.blue) * fraction
    return {
        red = red,
        green = green,
        blue = blue
    }
end

-- Function to determine the interpolated color based on gallimaufry count
local function determine_color(gallimaufry)
    local thresholds = {
	{
        value = 0,
        color = {
            red = 255,
            green = 0,
            blue = 0
        }
    }, -- Red
    {
        value = 20000,
        color = {
            red = 225,
            green = 165,
            blue = 0
        }
    }, -- Orange
    {
        value = 30000,
        color = {
            red = 255,
            green = 255,
            blue = 0
        }
    }, -- Yellow
    {
        value = 40000,
        color = {
            red = 0,
            green = 255,
            blue = 0
        }
    }, -- Green
    {
        value = 50000,
        color = {
            red = 0,
            green = 0,
            blue = 255
        }
    }, -- Blue
    {
        value = 60000,
        color = {
            red = 140,
            green = 0,
            blue = 140
        }
    } -- Purple
}

    for i = 1, #thresholds - 1 do
        local current = thresholds[i]
        local next = thresholds[i + 1]

        if gallimaufry >= current.value and gallimaufry < next.value then
            local fraction = (gallimaufry - current.value) / (next.value - current.value)
            return interpolate_color(current.color, next.color, fraction)
        end
    end

    -- If gallimaufry goes further we maintain the last color (purple)
    return thresholds[#thresholds].color
end

function format_with_commas(amount)
    local formatted = tostring(amount):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return formatted:sub(1, 1) == "," and formatted:sub(2) or formatted
end

local shard_metal_ids = {
    A = {
        shard = 9906,
        metal = 9918
    },
    B = {
        shard = 9907,
        metal = 9919
    },
    C = {
        shard = 9908,
        metal = 9920
    },
    D = {
        shard = 9909,
        metal = 9921
    },
    E = {
        shard = 9910,
        metal = 9922
    },
    F = {
        shard = 9911,
        metal = 9923
    },
    G = {
        shard = 9912,
        metal = 9924
    },
    H = {
        shard = 9913,
        metal = 9925
    }
}

local function has_shiny_plate()
    local key_items = windower.ffxi.get_key_items()
    for _, ki in ipairs(key_items) do
        if ki == 3300 then
            return true
        end
    end
    return false
end

local function has_item(item_id)
    local temp_items = windower.ffxi.get_items(3)
    for _, item in ipairs(temp_items) do
        if item.id == item_id then
            return true
        end
    end
    return false
end

-- Function to generate the display string for the shards and metals
local function get_sector_display()
    local display_str = ""
    local displayed_keys = {"A", "B", "C", "D", "E", "F", "G", "H"}
    
    for _, sector in ipairs(displayed_keys) do
        local ids = shard_metal_ids[sector]
        local shard_color = has_item(ids.shard) and "\\cs(0,255,0)√\\cr" or " "
        local metal_color = has_item(ids.metal) and "\\cs(0,255,0)√\\cr" or " "

        display_str = display_str .. sector .. ":" .. shard_color .. "," .. metal_color .. "|"
    end
    return display_str
end

local function start_shinyplate_timer()
	
	plates.shiny.start_time = os.time() -- Get the current real-world time
	plates.ruspix.start_time = (plates.shiny.start_time) + (plates.shiny.duration) -- Start Ruspix accumulation after 20 hours
	settings.plates.ruspix.start_time = plates.ruspix.start_time
    settings.plates.shiny.start_time = plates.shiny.start_time -- Save the start time to settings.xml
    settings:save()
end

local function load_timer_from_settings()
    if not settings then
        log('Settings table is nil. Retrying...')
        coroutine.sleep(1) -- Retry delay
        return load_timer_from_settings()
    end
    if settings.plates.shiny.start_time then
        plates.shiny.start_time = settings.plates.shiny.start_time
    else
        coroutine.sleep(1)  -- Small delay to retry loading
		log('No shinyplayte_start_time found in settings.xml for '..player_name)
        plates.shiny.start_time = settings.plates.shiny.start_time
    end
    plates.ruspix.start_time = settings.plates.ruspix.start_time 
    plates.ruspix.accumulated_time = settings.plates.ruspix.accumulated_time 
	coroutine.sleep(0.4)
	update_display()
end

local function save_ruspix_data()
		if  plates.ruspix.accumulated_time ~= settings.plates.ruspix.accumulated_time then
		    settings.plates.ruspix.accumulated_time = plates.ruspix.accumulated_time
			settings.plates.ruspix.start_time = os.time()
		    settings:save()
		end
end

-- Check to see if the bard's recast on 1hrs is low enough or the cor has used cutting cards.
local function one_hour_checker()
	local player = windower.ffxi.get_player()
	if player.main_job ~= 'COR' and player.main_job ~= 'BRD' then return end
	local abil_recasts = windower.ffxi.get_ability_recasts()[254] / 60
	if player.main_job == 'COR' then
		if abil_recasts == 0 then
			log("Cut the bard...")
			coroutine.sleep(1)
			log("Cut the bard...")
			if toggle_sound then windower.play_sound(sound_paths.notify) end
		end
	elseif player.main_job == 'BRD' then
		if abil_recasts > 0 then
			if abil_recasts > 33.75 then
				log("Ask for cutting cards...")
				coroutine.sleep(1)
				log("Ask for cutting cards...")
				if toggle_sound then windower.play_sound(sound_paths.notify) end
			elseif oh_notifier.five and abil_recasts > 23 then
				log("Ask for cutting cards...")
				coroutine.sleep(1)
				log("Ask for cutting cards...")
				if toggle_sound then windower.play_sound(sound_paths.notify) end
			elseif oh_notifier.six and abil_recasts > 17 then
				log("Ask for cutting cards...")
				coroutine.sleep(1)
				log("Ask for cutting cards...")
				if toggle_sound then windower.play_sound(sound_paths.notify) end
			end
		end
	end
end

local function magic_aggro_in_range()
    for _, mob in pairs(windower.ffxi.get_mob_array()) do
        if mob.valid_target and mob.hpp > 0 and mob.distance and mob.distance < 2500 and mob.name and (mob.name:find('Biune', 1, true) or mob.name:find('Fetid', 1, true)) then
            return true
        end
    end
    return false
end

local function check_yellow_hp(member_name, hpp)

    if os.time() - last_yellow_warning < 5 then
        return
    end

    for _, mob in pairs(windower.ffxi.get_mob_array()) do
        if mob.valid_target and mob.hpp > 0 and mob.distance and mob.distance < 2500 and mob.name and (mob.name:find('Cachaemic', 1, true) or mob.name:find('Gyvewrapped', 1, true)) then
            last_yellow_warning = os.time()
            log('WARNING: '..member_name..' is at '..hpp..'% HP with '..mob.name..' nearby!')
            windower.play_sound(sound_paths.doubleding)
            return true
        end
    end

    return false
end

local function get_nearest_npc()
    local player = windower.ffxi.get_mob_by_target('me')
    if not player then return end

    local nearest_index
    local nearest_distance_sq = math.huge

    local px, py, pz = player.x, player.y, player.z

    local current_sector = floor_detectionator

    if not current_sector and pz < 0 then
        current_sector = 'Upstairs'
    end

    for index, npc in pairs(npc_status) do
        if tracked_npc[index]
            and npc.x and npc.y and npc.z
            and not npc.hidden
            and not npc.dead
            and (not current_sector
                or current_sector == npc_sector[index]
                or (current_sector == 'Upstairs'
                    and npc_sector[index] and npc_sector[index] < 'E')) then

            local dx = px - npc.x
            local dy = py - npc.y
            local dz = pz - npc.z

            local distance_sq = dx * dx + dy * dy + dz * dz

            if distance_sq < nearest_distance_sq then
                nearest_index = index
                nearest_distance_sq = distance_sq
            end
        end
    end

    return nearest_index, math.sqrt(nearest_distance_sq), pz
end

local function vicinity_reader()
    local party = windower.ffxi.get_party()
    if not party then return false end

    local count = 0
    local cure_target
    local lowest_hp = 50
    local yellow_target
    local lowest_yellow_hp = 100
    local playboy = settings.auto_cure and windower.ffxi.get_player()
    local auto_cure = playboy and playboy.main_job == 'PLD'

    for i = 0, 5 do
        local member = party['p' .. i]
        if member and member.mob then
            local mob = member.mob
            if mob.valid_target and mob.distance then
                local distance = math.sqrt(mob.distance)
                if distance < 15 then
                    count = count + 1
                end
                -- Yellow HP detection
                if member.hpp and member.hpp > 0 and member.hpp < lowest_yellow_hp then
                    yellow_target = mob.name
                    lowest_yellow_hp = member.hpp
                end
                -- Auto-cure detection
                if auto_cure and distance < 20 and member.hpp and member.hpp > 0 and member.hpp < lowest_hp then
                    cure_target = mob.name
                    lowest_hp = member.hpp
                end
            end
        end
    end

    -- Check for nearby Cachaemic or Gyvewrapped mobs
    if yellow_target and lowest_yellow_hp < 75 then
        check_yellow_hp(yellow_target, lowest_yellow_hp)
    end

    -- Auto-cure
    if cure_target and os.time() - last_cure >= 15 then
        if windower.ffxi.get_spell_recasts()[4] == 0 then
            if not magic_aggro_in_range() then   -- This should be the only situation where you wouldn't want to auto-cure when all the other checks pass while the auto_cure option is on.
                last_cure = os.time()
                log('Party member has low HP; Curing '..cure_target..'.')
                windower.send_command('input /ma "Cure IV" ' .. cure_target)
            else
                log('Magic aggro mobs nearby, auto-cure disabled; '..cure_target..' is below 50% HP.')
            end
        end
    elseif cure_target then
        log(cure_target..' is below 50% HP.')
    end

    return count >= 6, lowest_yellow_hp
end

local function get_gallionaire_logo()

    local color = {red = 0, green = 0, blue = 255}

    if flags.polling_zone and not flags.zoning then

        local nearby, lowest_hp = vicinity_reader()
        if lowest_hp and lowest_hp < 25 then
            color = {red = 255, green = 0, blue = 0}
        elseif lowest_hp and lowest_hp < 50 then
            color = {red = 255, green = 128, blue = 0}
        elseif lowest_hp and lowest_hp < 75 then
            color = {red = 255, green = 255, blue = 0}

        elseif nearby then
            color = {red = 187, green = 255, blue = 0}
        end
    end

    local logo_str = string.format(
        '\\cs(%d,%d,%d)Galli\\cr\\cs(%d,%d,%d)onaire™\\cr',
        color.red, color.green, color.blue,
        color.red, color.green, color.blue
    )

    return logo_str
end

-- Get a count on sapphires and starstones while in Leafallia to cue a gallimaufry check when reforging gear.
function count_rakaznar_gems()
    local starstone_count = 0
    local sapphire_count = 0
    local bags = {
        'inventory', 'safe', 'safe2', 'storage', 'locker',
        'satchel', 'sack', 'case', 'wardrobe', 'wardrobe2',
        'wardrobe3', 'wardrobe4', 'wardrobe5', 'wardrobe6',
        'wardrobe7', 'wardrobe8'
    }
    for _, bag_name in ipairs(bags) do
        local bag_items = windower.ffxi.get_items(bag_name)
        if bag_items and bag_items.max > 0 then 
            for _, item in ipairs(bag_items) do
                if item.id == 9928 then
                    starstone_count = starstone_count + item.count
                elseif item.id == 9927 then
                    sapphire_count = sapphire_count + item.count
                end
            end
        end
    end
    return starstone_count + sapphire_count
end

local function update_ruspix_display()
    local now = os.time()
    local ruspix = plates.ruspix
    local saved = settings.plates.ruspix

    ruspix.start_time = saved.start_time or 0
    ruspix.accumulated_time = saved.accumulated_time or 0

    -- Calculate accumulated time
    if ruspix.start_time > 0 and now > ruspix.start_time then
        ruspix.accumulated_time = ruspix.accumulated_time
            + (now - ruspix.start_time) / ruspix.accumulation_rate
    end

    -- Apply manually entered time
    local manual_update = (ruspix.manually_entered or 0) > 1

    if manual_update then
        ruspix.accumulated_time = ruspix.manually_entered
        ruspix.manually_entered = 0
    end

    -- Cap accumulation at 20 hours
    ruspix.accumulated_time = math.min(ruspix.accumulated_time, 72000)

    -- Save accumulated time periodically or after manual entry
    if manual_update or now - ruspix_updatinator >= 60 then
        if manual_update or ruspix.accumulated_time ~= saved.accumulated_time then
            saved.accumulated_time = ruspix.accumulated_time
            saved.start_time = now
            ruspix.start_time = now
            settings:save()
        end
        ruspix_updatinator = now
    end

    -- Format accumulated time
    local hours = math.floor(ruspix.accumulated_time / 3600)
    local minutes = math.floor(ruspix.accumulated_time % 3600 / 60)

    -- Determine recharge availability
    local shinyplate_remaining = plates.shiny.cooldown_seconds - (now - plates.shiny.start_time)

    local can_recharge = ruspix.accumulated_time >= shinyplate_remaining and not flags.in_sortie_zone

    -- Determine display color
    local r, g, b = 0, 60, 210

    if ruspix.accumulated_time >= 72000 then
        r, g, b = 187, 255, 0
    elseif ruspix.accumulated_time >= 36000 then
        r, g, b = 160, 255, 255
    end

    return string.format('\\cs(%d,%d,%d)%02d:%02d\\cr', r, g, b, hours, minutes), can_recharge
end

local function update_shinyplate_display()
    if not plates.shiny.start_time then
        return ""
    end

    local real_time = os.time()
    local elapsed_time = real_time - plates.shiny.start_time
    
    remaining_time = plates.shiny.cooldown_seconds - elapsed_time

    if remaining_time < 0 then
        remaining_time = 0
    end

    local hours = math.floor(remaining_time / 3600)
    local minutes = math.floor((remaining_time % 3600) / 60)
    local seconds = math.floor(remaining_time % 60 )
    local color = {red = 0, green = 60, blue = 210} -- Red by default
    if remaining_time <= 80 * 60 then
        color = {red = 187, green = 255, blue = 0} -- Light-blue when less than 1 hour
    elseif remaining_time <= 10 * 60 * 60 then
        color = {red = 160, green = 255, blue = 255} -- Medium-blue in the middle
    end

    local time_str = string.format('\\cs(%d,%d,%d)%02d:%02d\\cr', color.red, color.green, color.blue, hours, minutes)
    
    return time_str
end

function update_display()
	local time_str = update_shinyplate_display()
	local ruspix_time_str, can_recharge = update_ruspix_display()
	-------------------Cutting cards / SV/CC notifier------------------------------
	    if flags.in_sortie_zone and not flags.zoning then
			if last_zone_time then
			    local time_since_entry = (os.time() - last_zone_time) / 60
				if time_since_entry > 30 and not oh_notifier.six then
					oh_notifier.six = true
					one_hour_checker()
				elseif time_since_entry > 24 and not oh_notifier.five then
					oh_notifier.five = true
					one_hour_checker()
				elseif time_since_entry > 18 and not oh_notifier.four then
					oh_notifier.four = true
					one_hour_checker()
				elseif time_since_entry > 16 and not oh_notifier.three then
					oh_notifier.three = true
					one_hour_checker()
				elseif time_since_entry > 14 and not oh_notifier.two then
					oh_notifier.two = true
					one_hour_checker()
				elseif time_since_entry > 12 and not oh_notifier.one then
					oh_notifier.one = true
					one_hour_checker()
				end
			else
				last_zone_time = settings.last_zone_time or os.time()
                local stale_check = (os.time() - last_zone_time) / 60
                if stale_check > 62 then -- It was a different run, setting didn't get updated.
                    last_zone_time = os.time()
                end
                settings.last_zone_time = last_zone_time
                config.save(settings)
			end
		end
	-------------------------------------------------------------------------------
	if remaining_time <= 0 then
        if not flags.entered_sortie and flags.entered_sortie_now then
            -- you weren't in sortie, and now you are - start the timer.
		    settings.plates.ruspix.accumulated_time = plates.ruspix.accumulated_time
		    settings:save()
            start_shinyplate_timer()
			
        end
	end
        flags.entered_sortie = flags.entered_sortie_now
		
        local grabbed_shiny_plate_now = has_shiny_plate()
        if not plates.shiny.grabbed_shiny_plate and grabbed_shiny_plate_now then
            if flags.in_leafalia then
                -- You are in Leafallia and you didn't have shinyplate, and now you do - update Ruspix plate accumulated time.
                plates.ruspix.accumulated_time = plates.ruspix.accumulated_time - remaining_time
                plates.shiny.start_time = plates.shiny.start_time - remaining_time
                plates.ruspix.start_time = os.time()
                settings.plates.shiny.start_time = plates.shiny.start_time
                settings.plates.ruspix.accumulated_time = plates.ruspix.accumulated_time
                settings.plates.ruspix.start_time = plates.ruspix.start_time
                settings:save()
                coroutine.sleep(2)
                windower.send_command('ga reset')
        ---------------Handle Shinyplate reset campaign------------------------
            elseif flags.in_sortie_zone then
                if flags.zoning then  
                    grabbed_shiny_plate_now = false -- We just came in so don't get it twisted.
                else
                    log('Shinyplate reset.')
                    plates.shiny.start_time = plates.shiny.start_time - remaining_time
                    settings.plates.shiny.start_time = plates.shiny.start_time
                    plates.ruspix.start_time = os.time()
                    settings.plates.ruspix.start_time = plates.ruspix.start_time
                    settings:save()
                end
            end
            ------------------------------------------------------------------------
        end
        plates.shiny.grabbed_shiny_plate = grabbed_shiny_plate_now
        if flags.in_leafalia then
            upgrade_gear_checker = count_rakaznar_gems()
            -- Upgrade Gallimaufry since we have upgraded a piece of gear
            if upgrade_gear_checker ~= new_upgrade_gear_checker then
                induct_data()
                coroutine.schedule(update_display, 2)
                new_upgrade_gear_checker = upgrade_gear_checker
            end
        end
	---------------------------------------------------------------
	--8888888888888888888888888888888888888888888888888888888888888888888888888888888888
	if earned_gallimaufry ~= 0 and earned_gallimaufry < newly_earned_gallimaufry then--8              
	   earned_gallimaufry = newly_earned_gallimaufry                                 --8
	else                                                                             --8
		newly_earned_gallimaufry = earned_gallimaufry                                --8
	end                                                                              --8
    if earned_gallimaufry < 0 then                                                   --8
    earned_gallimaufry = 0                                                           --8
    end	                                                                             --8             
	--8888888888888888888888888888888888888888888888888888888888888888888888888888888888
    if flags.in_silverknife then
        if flags.upgraded_weapon then 
            interaction_delay = interaction_delay + 1
            if interaction_delay > 4 then
                interaction_delay = 0
                flags.upgraded_weapon = false
                induct_data()
            end
        end
    end

	local dot_color = can_recharge and "\\cs(187,255,0)√\\cr" or "\\cs(140,140,140) \\cr"
	local frag_1 = has_item(9914) and "\\cs(187,255,0)√ \\cr" or "\\cs(140,140,140) \\cr"
	local frag_2 = has_item(9915) and "\\cs(187,255,0)√ \\cr" or "\\cs(140,140,140) \\cr"
	local frag_3 = has_item(9916) and "\\cs(187,255,0)√ \\cr" or "\\cs(140,140,140) \\cr"
	local frag_4 = has_item(9917) and "\\cs(187,255,0)√ \\cr" or "\\cs(140,140,140) \\cr"
	local seal = has_item(9926) and "\\cs(187,255,0)√ \\cr" or "\\cs(140,140,140) \\cr"
    -- Determine the color for earned_gallimaufry based on its value
    local color = determine_color(earned_gallimaufry)
	
    -- Format the text with earned_gallimaufry in a specific color
    local shard_metal_display = ""
    
    -- Check if the player is in Sortie zone and append the shard/metal section
	
    if flags.in_sortie_zone == true then
        shard_metal_display = " | Shard/Metal  " .. get_sector_display() .. "Aminon Frags: " .. frag_1 .. frag_2 .. frag_3 .. frag_4 .. "| Seal: " .. seal

	else
		--sortie_display:hide()
    end
	
	local Gallionaire_logo = get_gallionaire_logo()
    local text = string.format(
        '%s | %s %s | %s | Gallimaufry: %s | Instance Record: %s | \\cs(%d,%d,%d)Instance Gallimaufry: %s\\cr%s',
        Gallionaire_logo, dot_color, ruspix_time_str,time_str, format_with_commas(previous_gallimaufry), format_with_commas(gallimaufry_record), color.red, color.green,
        color.blue, format_with_commas(earned_gallimaufry), shard_metal_display)
    -------------------------------------------------------------
    -- white
    display:color(255, 255, 255)

    -- Update display with formatted text
    display:text(text)

    display_message(earned_gallimaufry)
end
function update_sortie_display()
    local lines = {}

    -- Find the nearest NPC
    local nearest_index, nearest_distance, zizzle = get_nearest_npc()

    for i = 1, #sectors do
        table.insert(lines, string.format('Sector #%s', sectors[i].name))

        for j = 1, #sectors[i].npcs do
            local index = sectors[i].npcs[j]
            local location = 'Unknown'

            if npc_status[index] then
                if npc_status[index].map then
                    location = map_location[npc_status[index].map][npc_status[index].position] or 'Unknown'
                    -------Deal with the gd pig and narakal n bitzer @ G. Rashin frashin rashin.
                    if type(location) == 'table' then
                        location = location[sectors[i].name] or 'Unknown'
                    end
                    -- Deal with the overlap in F
                    if npc_status[index].map == 12
                        and npc_status[index].position == '(H-8)'
                        and npc_status[index].x then

                        location = npc_status[index].x < 805
                            and '#F boss, SE'
                            or 'OffPath, NW'
                    end

                    location = string.format('\\cs(%s)%s\\cr', j == 1 and '255,95,101' or '193,100,255', location)
                end

                if npc_status[index].hidden then
                    location = 'Not Spawned'
                end

                if npc_status[index].dead then
                    location = '\\cs(51,240,65)Dead\\cr'
                end
                -- Display conditions with current implementation are any distance while upstairs and sector specific while downstairs if sector is known, or any NPC within 120 yalms if sector is not known and user is in basement.
                if index == nearest_index
                    and (floor_detectionator
                        or (nearest_distance < 120 or zizzle < 0)) then

                    location = location .. string.format(
                        ' \\cs(255,255,102)[%.1fy]\\cr',
                        nearest_distance
                    )
                end
            end

            local line = string.format('    %s = %s', tracked_npc[index], location)
            local visible_line = line:gsub('\\cs%([^)]*%)', ''):gsub('\\cr', '')

            table.insert(lines, line .. string.rep(' ', math.max(0, 41 - #visible_line)))
        end
    end

    local display_text = table.concat(lines, '\n')

    if display_text ~= last_display_text then
        sortie_display:text(display_text)
        last_display_text = display_text
    end

    if not sortie_display:visible() then
        sortie_display:show()
    end
end

local function is_aminon_active()
    local mobs = windower.ffxi.get_mob_array()

    for _, mob in pairs(mobs) do
        if mob.name == 'Aminon' then
            return mob.hpp > 0
        end
    end

    return false
end

local aminon_tp = 0
local aminon_tp_checkpoint = 0
local aminon_tp_warning_played = false

local magic_feed    = settings.magic_feed or 59.0
local physical_feed = settings.physical_feed or 60.0
local tank_feed     = settings.tank_feed or 250.0

local absorb_samples = settings.absorb_samples or 0

local spells_since_absorb = 0
local ws_since_absorb = 0
local hits_since_absorb = 0

local last_absorb_time = nil

local regain_per_tick = 50

local function floor2(value)
    return math.floor(value * 100) / 100
end

----------------------------------------------------------------------
-- Current TP Estimate
----------------------------------------------------------------------
local function get_current_aminon_tp()

    if not last_absorb_time then
        return math.max(0, aminon_tp_checkpoint)
    end

    local elapsed = os.time() - last_absorb_time

    -- Continuous Regain Model
    local regain_tp = elapsed * (regain_per_tick / 3)

    return math.max(0, aminon_tp_checkpoint + regain_tp)
end

----------------------------------------------------------------------
-- Learning
----------------------------------------------------------------------
local function learn_tp_feed(actual_tp)

    local estimated_tp = get_current_aminon_tp()

    local error = actual_tp - estimated_tp

    absorb_samples = absorb_samples + 1

    -- Slightly slower convergence
    local learning_rate = math.max(
        0.02,
        0.15 / math.sqrt(absorb_samples)
    )

    local spell_tp =
        spells_since_absorb * magic_feed

    local ws_tp =
        ws_since_absorb * physical_feed

    local hit_tp =
        hits_since_absorb * tank_feed

    local total_tp =
        spell_tp + ws_tp + hit_tp

    if total_tp > 0 then

        local spell_weight = spell_tp / total_tp
        local ws_weight    = ws_tp / total_tp
        local hit_weight   = hit_tp / total_tp

        local spell_error = error * spell_weight
        local ws_error    = error * ws_weight
        local hit_error   = error * hit_weight

        if spells_since_absorb > 0 then
            magic_feed = floor2(
                magic_feed +
                ((spell_error / spells_since_absorb) * learning_rate)
            )
        end

        if ws_since_absorb > 0 then
            physical_feed = floor2(
                physical_feed +
                ((ws_error / ws_since_absorb) * learning_rate)
            )
        end

        if hits_since_absorb > 0 then
            tank_feed = floor2(
                tank_feed +
                ((hit_error / hits_since_absorb) * learning_rate)
            )
        end

        ------------------------------------------------------------------
        -- Sanity Clamps
        ------------------------------------------------------------------
        magic_feed    = math.max(50, math.min(100, magic_feed))
        physical_feed = math.max(50, math.min(100, physical_feed))
        tank_feed     = math.max(60, math.min(120, tank_feed))
    end

    settings.magic_feed = magic_feed
    settings.physical_feed = physical_feed
    settings.tank_feed = tank_feed
    settings.absorb_samples = absorb_samples

    config.save(settings)

    spells_since_absorb = 0
    ws_since_absorb = 0
    hits_since_absorb = 0
end

----------------------------------------------------------------------
-- TP Feed Helpers
----------------------------------------------------------------------
local function add_spell_tp()
    aminon_tp_checkpoint =
        aminon_tp_checkpoint + magic_feed

    spells_since_absorb =
        spells_since_absorb + 1
end

local function add_ws_tp(supplement)
    if supplement == nil then supplement = 0 end
    aminon_tp_checkpoint =
        aminon_tp_checkpoint + physical_feed + supplement

    ws_since_absorb =
        ws_since_absorb + 1
end

local function add_tank_tp()
    aminon_tp_checkpoint =
        aminon_tp_checkpoint + tank_feed

    hits_since_absorb =
        hits_since_absorb + 1
end

----------------------------------------------------------------------
-- Display
----------------------------------------------------------------------
local function update_aminon_display()

    local current_tp =
        math.floor(get_current_aminon_tp())

    local player_lines = {}

    for name, data in pairs(absorb_counts) do

        local last_num =
            string.format("%4d", data.last)

        local last_str

        if data.last > 300 then
            last_str = string.format(
                "\\cs(255,0,0)%s\\cr",
                last_num
            )
        else
            last_str = last_num
        end

        table.insert(
            player_lines,
            string.format(
                "%-12s | Count:%3d | Last:%s | Total:%5d",
                name,
                data.count,
                last_str,
                data.total
            )
        )
    end

    table.sort(player_lines)

    local lines = {}

    local tp_line

    if current_tp >= 850 then

        tp_line = string.format(
            "\\cs(255,0,0)Aminon\'s estimated TP: %d\\cr",
            current_tp
        )

        if not aminon_tp_warning_played then
            aminon_tp_warning_played = true
            if settings.toggle_sound then
                windower.play_sound(sound_paths.warning)
            end
        end

    elseif current_tp >= 700 then

        tp_line = string.format(
            "\\cs(255,255,0)Aminon\'s estimated TP: %d\\cr",
            current_tp
        )

        aminon_tp_warning_played = false

    else

        tp_line = string.format(
            "Aminon\'s estimated TP: %d",
            current_tp
        )

        aminon_tp_warning_played = false
    end

    table.insert(lines, tp_line)
    table.insert(lines, "---------------------------------------------------")

    for _, line in ipairs(player_lines) do
        table.insert(lines, line)
    end

    aminon_display:text(
        table.concat(lines, '\n')
    )
end
local monk_player = nil
--aminon_display:show()
windower.register_event('action', function(act)
    --print(act.category)
    if not flags.in_sortie_zone then return end

    -------------------------------------------------------------------------
    -- Aminon TP Feed Tracking
    -------------------------------------------------------------------------

        local doer = windower.ffxi.get_mob_by_id(act.actor_id)

        if doer and doer.name == "Aminon" then

            local target = act.targets[1]

            if target then

                local maintarget = windower.ffxi.get_mob_by_id(target.id)

                if maintarget then

                    if act.category == 7 then

                        local paralyzed = false

                        for _, action in ipairs(target.actions or {}) do
                            if action.animation == 508 and action.message == 0 and action.param == 0 then -- this is just a paralysis proc.
                                paralyzed = true
                                break
                            end
                        end

                        if not paralyzed then
                            windower.play_sound(sound_paths.fahh)
                            windower.add_to_chat(167, 'Gallionaire: TP move detected.')
                            last_absorb_time = os.time()
                            aminon_tp_checkpoint = 0
                            update_aminon_display()
                        end

                        return
                    end

                    for _, action in ipairs(target.actions) do

                        if (action.param or 0) > 0 then
                            if settings.toggle_sound then
                                windower.play_sound(sound_paths.extrafeed)
                            end
                            add_tank_tp()
                    
                            local tip
                            if aminon_tp_checkpoint > 500 then
                                tip = 'Gallionaire: %s took damage, estimated TP: %d. Hold offense until an absorb has landed!'
                            else
                                tip = 'Gallionaire: %s took damage, Aminon\'s estimated TP: %d.'
                            end
                            windower.add_to_chat(167,(tip):format(maintarget.name, aminon_tp_checkpoint))
                            update_aminon_display()
                            return
                        end
                    end
                end
            end
        end
    -------------------------------------------------------------------------
    -- Monk Exception setter.
    -------------------------------------------------------------------------  
    if not monk_player and act.category == 6 then --Jump right over this once monk var is set.
        for _, target in ipairs(act.targets) do
            for _, action in ipairs(target.actions) do
                if action.message == 110 and act.param == 82 then
                    monk_player = doer.name  -- Set monk_player variable.
                    return 
                end
            end
        end
    end
        --
    -------------------------------------------------------------------------
    -- Absorb TP Tracking
    -------------------------------------------------------------------------
    local action = act.targets[1].actions[1]
    local message = action.message
    if act.category == 4 or act.category == 3 or act.category == 1 then

        local spell_id = act.param
        local doer = windower.ffxi.get_mob_by_id(act.actor_id)

        local shitheels = act.targets
        if not shitheels[1] then
            return
        end

        local maintarget = windower.ffxi.get_mob_by_id(shitheels[1].id)

        if doer and maintarget and maintarget.name == "Aminon" then

            if doer.name and spell_id == 275 then

                local absorbed = 0

                for _, target in ipairs(act.targets) do
                    for _, action in ipairs(target.actions) do
                        absorbed = absorbed + (action.param or 0)
                    end
                end
                if absorbed > 0 then
                    --local actual_tp_before = absorbed / 0.4
                    local actual_tp_before, tp_if_full, tp_if_half, full_error, half_error, estimated_tp
                    estimated_tp = get_current_aminon_tp()
                    tp_if_full = absorbed / 0.4
                    tp_if_half = absorbed / 0.2
                    full_error = math.abs(tp_if_full - estimated_tp)
                    half_error = math.abs(tp_if_half - estimated_tp)
                    if full_error < half_error then
                        --windower.add_to_chat(207,('Gallionaire: %s absorbed 40%% of Aminon\'s TP.'):format(doer.name))
                        actual_tp_before = tp_if_full
                    else
                        --windower.add_to_chat(207,('Gallionaire: Resisted. %s absorbed 20%% of Aminon\'s TP.'):format(doer.name))
                        actual_tp_before = tp_if_half
                    end
                    learn_tp_feed(actual_tp_before)
                    aminon_tp_checkpoint = absorbed * 1.5
                    last_absorb_time = os.time()
                else
                    if settings.toggle_sound then
                        windower.play_sound(sound_paths.absorbfail)
                    end
                    windower.add_to_chat(
                        167,
                        'Gallionaire: Absorbed for 0 TP be advised; Ensure Dark Threnody II and Frazzle III are on.'
                    )
                    last_absorb_time = os.time()
                end

                

                if not absorb_counts[doer.name] then
                    absorb_counts[doer.name] = {
                        count = 0,
                        last = 0,
                        total = 0
                    }
                end

                local entry = absorb_counts[doer.name]

                entry.count = entry.count + 1
                entry.last  = absorbed
                entry.total = entry.total + absorbed

                if absorbed >= 360 then
                    if settings.toggle_sound then
                        windower.play_sound(sound_paths.warning)
                    end
                    windower.add_to_chat(167,'Gallionaire: Aminon\'s TP exceeded 900.')
                end
                aminon_display:show()
                update_aminon_display()
            end
            ------------------------------------------------------------------
            -- TP Feed
            ------------------------------------------------------------------
            local ws_id = act.param
            local supplement = 0
            if action.message == 252 or action.message == 2 then
                if aminon_tp_checkpoint > 850 then
                    aminon_tp_warning_played = false
                end
                add_spell_tp()
                aminon_display:show()
                update_aminon_display()
            elseif action.message == 185 then
                if aminon_tp_checkpoint > 850 then
                    aminon_tp_warning_played = false
                end
                if ws_id and ws_id == 232 then
                    supplement = 25
                elseif ws_id and ws_id == 31 then
                    supplement = -15
                elseif doer.name == monk_player then
                    supplement = -55
                end
                add_ws_tp(supplement)
                aminon_display:show()
                update_aminon_display()
            elseif act.category == 1 then
                if doer.name == monk_player then
                    supplement = -55
                else
                    windower.add_to_chat(
                        167,
                        ('Gallionaire: %s is engaged and feeding TP! Aminon\'s estimated TP: %d')
                            :format(doer.name, aminon_tp_checkpoint)
                    )
                    if settings.toggle_sound then
                        windower.play_sound(sound_paths.bruh)
                    end
                end
                add_ws_tp(supplement)
                aminon_display:show()
                update_aminon_display()
            end
        elseif aminon_display:visible() then 
            if not is_aminon_active() then  -- Make sure we are still fighting Aminon to kill the TP readout incase things go awry and it isn't killed the normal way.
                aminon_tp = 0
                aminon_tp_checkpoint = 0
                last_absorb_time = nil
                absorb_samples = 0
                aminon_display:hide()
            end
        end
    end
end)

toggle_sound = true
toggle_sound = settings.toggle_sound

-- Function to toggle the sound
local function toggleSound()
    toggle_sound = not toggle_sound
    if toggle_sound then
        windower.add_to_chat(207, "Sound effects are now ON.")
    else
        windower.add_to_chat(207, "Sound effects are now OFF.")
    end
    settings.toggle_sound = toggle_sound
    config.save(settings)
end

windower.register_event('login', function()
    -- Check the player name or ID on login
    local player = windower.ffxi.get_player()
    if player and player.name ~= current_character then
	    coroutine.sleep(5)
	    induct_data()
		coroutine.sleep(3)
        print('Character switched from '..current_character..' to '..player.name)
        --settings = config.load(('data/settings_%s.xml'):format(player.name),defaultoids)
        windower.send_command('ga r')
        current_character = player.name
    end
end)
-- Commands
windower.register_event('addon command', function(...)
    local args = {...}
    args[1] = args[1]:lower()
    if args[2] then
        args[2] = args[2]:lower()
    end
    if args[1] == 'reset' then 
		earned_gallimaufry = 0
		aminon_display:hide()
        update_display()
    elseif args[1] == 'reload' or args[1] == 'r' then
        windower.send_command('lua r gallionaire')
    elseif args[1] == 'togglesound' or args[1] == 'ts' then
        toggleSound()
    elseif args[1] == 'show' then
        display:show()
    elseif args[1] == 'hide' then
        display:hide()
	elseif args[1] == 'pickup' then
        start_shinyplate_timer()
		coroutine.sleep(0.2)
		update_display()
        --------------------------------------------
	elseif args[1] == 'resettimer' then
		plates.shiny.start_time = plates.shiny.start_time - remaining_time + (remaining_time * .0001)  
		plates.shiny.timer = plates.shiny.start_time
		settings.plates.shiny.start_time = plates.shiny.start_time
		settings.plates.ruspix.start_time = os.time() 
		settings:save()
		plates.ruspix.start_time = settings.plates.ruspix.start_time
		update_display()
    elseif args[1] == 'setruspix' then
        plates.ruspix.manually_entered = tonumber(args[2])
		update_display()
        --------------------------------------------
    elseif args[1] == 'tp' then
		if aminon_display:visible() then
			aminon_display:hide()
		else
			aminon_display:show()
		end
    elseif args[1] == 'tpreset' then
        absorb_counts = {}
		aminon_display:hide()
		update_aminon_display()
        log('Absorb-TP readout reset.')
    elseif args[1] == 'autocure' then
        settings.auto_cure = not settings.auto_cure
        if settings.auto_cure then
            log('Auto-cure (with 15s cooldown) for PLD main job is now ON.')
        else
            log('Auto-cure for PLD main job is now OFF.')
        end
    elseif args[1] == 'auto' then
        if args[2] == 'on' then
            settings.Auto = true
        elseif args[2] == 'off' then
            settings.Auto = false
		else
			if settings.Auto == true then
				settings.Auto = false
			else
				settings.Auto = true
			end
        end
        update_doors()
        log('Automatic door opening %s.':format(settings.Auto and 'enabled' or 'disabled'))
        settings:save()
    elseif args[1] == 'help' then
        --windower.add_to_chat(207, 'Gallionaire help:')
        windower.add_to_chat(207, 'Commands: \n //ga reset \n //ga togglesound / ts \n //ga reload / r \n //ga hide \n //ga show \n //ga tp \n //ga autocure \n //ga setruspix \n //ga tpreset ')
        windower.add_to_chat(207, ' \nreset : sets the instance gallimaufry to 0.')
        windower.add_to_chat(207, ' \ntogglesound / ts: toggle sound fx off & on (default On).')
        windower.add_to_chat(207, ' \nshow: makes the display visible (default).')
        windower.add_to_chat(207, ' \nhide: hides the display box')
		windower.add_to_chat(207, ' \ntp : Toggles visibility of the Aminon absorb-tp readout')
		windower.add_to_chat(207, ' \ntpreset : resets the Aminon absorb-tp readout')
		windower.add_to_chat(207, ' \nsetruspix: manually update your ruspix plate timer (when you first enter sortie it will tell you the # of seconds, enter //ga setruspix thisnumber  to update the timer if needed.)')
        windower.add_to_chat(207, ' \nauto: toggles auto-door-opening (targeting not required).')
        windower.add_to_chat(207, ' \nautocure: toggles auto-curing for PLD main job when a party member is below 50% HP while inside Sortie; This is primarily to help guard against deaths of people that are taking damage much faster than they should be since some players wish to increase their DT through the roof to increase their dmg output by 2%.')
        windower.add_to_chat(207, ' \nreload / r: reloads addon.')
        windower.add_to_chat(207, 'Enjoy!')
	else
		log('You went full retard... you never go full retard.')
		coroutine.sleep(2)
		windower.send_command('ga help')
    end
end)

-- Save the highest record when the addon is unloaded or the player zones out
function save_record()
    if earned_gallimaufry > 1 and earned_gallimaufry > gallimaufry_record and earned_gallimaufry < 100000 then
        gallimaufry_record = earned_gallimaufry
        settings.gallimaufry_record = gallimaufry_record
        settings:save()
		coroutine.sleep(0.2)
		update_display()
    end
    coroutine.sleep(1)
    if gallimaufry_record >= earned_gallimaufry then
        windower.send_command('ga reset')
		coroutine.sleep(0.2)
		update_display()
    end
    
end

local function check_zone()
	local zone_id = windower.ffxi.get_info().zone
    if zone_id == 275 or zone_id == 133 or zone_id == 189 then
        flags.in_sortie_zone = true
		flags.polling_zone = true
		flags.entered_sortie_now = true
        flags.in_leafalia = false
        flags.in_silverknife = false
        coroutine.schedule(function()
            induct_data()
			if settings.carryOverGalli > 0 then
				zone_in_amount = settings.carryOverGalli 
			else
				zone_in_amount = previous_gallimaufry
			end
			settings.carryOverGalli = zone_in_amount
			earned_gallimaufry = previous_gallimaufry - zone_in_amount
			config.save(settings)
			absorb_counts = {}
            update_display()
        end, 2)
	elseif zone_id == 267 or zone_id == 281 or zone_id == 283 then
        flags.polling_zone = true
        if zone_id == 283 then
            flags.in_silverknife = true
        else
            flags.in_silverknife = false
        end
        if zone_id == 281 then
            flags.in_leafalia = true
        else
            flags.in_leafalia = false
        end
        settings.carryOverGalli = 0
        settings.last_zone_time = nil
        config.save(settings)
    else
        flags.in_silverknife = false
        flags.in_leafalia = false
        flags.in_sortie_zone = false
		flags.entered_sortie_now = false
        settings.carryOverGalli = 0
        settings.last_zone_time = nil
        config.save(settings)
    end
end
windower.register_event('outgoing chunk', function(id, data, modified, injected, blocked)

    if not flags.in_sortie_zone or id ~= 0x05C or blocked then
        return
    end

    local packet = packets.parse('outgoing', modified or data)
    local sector = packet and sector_lookup[packet['Menu ID']]

    if sector then
        floor_detectionator = sector
        update_sortie_display()
    end
end)
windower.register_event('unload', function() 
	if flags.in_sortie_zone and earned_gallimaufry > 0 then
		settings.carryOverGalli = zone_in_amount
        settings.last_zone_time = last_zone_time
        config.save(settings)
	end
	save_record()
	save_ruspix_data()
end)

windower.register_event('load', function()
    windower.add_to_chat(207,'Welcome to Gallionaire 2.7.1! \n//ga help for a list of commands.')
    display:show()
	update_display()
	windower.play_sound(sound_paths.loading)
    coroutine.schedule(function()
		load_timer_from_settings()
		check_zone()
    end, 1)
    local player = windower.ffxi.get_player()
    if player then
        current_character = player.name
    end
    if tracked_zone[windower.ffxi.get_info().zone] then
        next_refresh = os.time() + 20
    end
end)

windower.register_event('zone change', function(new_id, old_id)
    flags.zoning = true
    flags.npc_data_ready = false
    floor_detectionator = nil
    last_display_text = nil
	oh_notifier = {}
    coroutine.schedule(function()
        flags.zoning = false
    end, 10)
    coroutine.schedule(function()
		if new_id == 275 or new_id == 133 or new_id == 189 then
			last_threshold = 0
			flags.polling_zone = true
			flags.in_sortie_zone = true
			flags.entered_sortie_now = true
            flags.in_leafalia = false
            flags.in_silverknife = false
			windower.send_command('ga reset')
			absorb_counts = {}
			induct_data()
			zone_in_amount = previous_gallimaufry
			settings.carryOverGalli = zone_in_amount
            last_zone_time = os.time()
            settings.last_zone_time = last_zone_time
			config.save(settings)
			update_display()
		elseif new_id == 267 or new_id == 281 or new_id == 283 then
			flags.polling_zone = true
            if new_id == 283 then
                flags.in_silverknife = true
            else
                flags.in_silverknife = false
            end
            if new_id == 281 then
                flags.in_leafalia = true
            else
                flags.in_leafalia = false
            end
		else
            flags.in_leafalia = false
            flags.in_silverknife = false
			flags.polling_zone = false
		end
		if old_id == 275 or old_id == 133 or old_id == 189 then
			flags.in_sortie_zone = false
			flags.entered_sortie_now = false
			zone_in_amount = nil
			settings.carryOverGalli = 0
            settings.last_zone_time = nil
            last_zone_time = nil
			config.save(settings)
			log('Total haul: ' .. earned_gallimaufry)
			save_record()
		end
	end,6)
	-----------------------------------
    npc_status = {}
    if tracked_zone[new_id] then
        next_refresh = os.time() + initial_delay
    else
        next_refresh = nil
        sortie_display:text('')
        sortie_display:hide()
    end
	--------------------------------------
	last = {}
    doors:clear()
end)

windower.register_event('prerender', function()
    if not windower.ffxi.get_info().logged_in then
        frame_count = 0
        return
    end
	if flags.in_sortie_zone then
		frame_count = frame_count + 1
		if frame_count == 30 then
            if aminon_display:visible() then
                update_aminon_display()
            end
			update_doors()
			frame_count = 0
		end
		local open = T{}
		if settings.Auto then
			for index in doors:it() do
				local door = windower.ffxi.get_mob_by_index(index)
				if check_door(door) then
					open[door.index] = door.id
				end
			end
		else
			local door = windower.ffxi.get_mob_by_target()
			if door and check_door(door) then
				open[door.index] = door.id
			end
		end

		for id, index in open:it() do
			packets.inject(packets.new('outgoing', 0x01A, {
				['Target'] = id,
				['Target Index'] = index
			}))
			last[index] = os.time()
		end
	end
end)

local last_distance_update = 0
local distance_update_interval = 0.3  -- redrawing the box twice per second seems to be about as often as we want to do with current implementation without getting a noticeable jitter.

windower.register_event('postrender', function()

    -- Update NPC distances independently of the scan interval
    if os.clock() - last_distance_update >= distance_update_interval then
        last_distance_update = os.clock()

        if flags.npc_data_ready and tracked_zone[windower.ffxi.get_info().zone] then
            update_sortie_display()
        end
    end

    -- Periodic NPC scanning
    if not next_refresh or next_refresh > os.time() then return end

    windower.add_to_chat(207, 'Gallionaire scanning NPCs ...')
    next_refresh = os.time() + refresh_interval

    for index, _ in pairs(tracked_npc) do
        npc_status[index] = npc_status[index] or {}
        npc_status[index].wait_ping = true
        windower.packets.inject_outgoing(0x016, string.pack('IHH', 0x0216, index, 0))
    end
end)

windower.register_event('time change', function()
    if flags.polling_zone then
		update_display()
    else
		local the_real = os.time() 
		if the_real % 3 == 0 then
			update_display()
		end
    end
end)