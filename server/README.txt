Allied Forces Item Pack - loot file for server owners
=====================================================

This file makes the Jerrycan Hauler backpack, the Field Cape and the Field Vest Pack spawn as loot. It only matters on the
server; players do not need it.

Class names
  AF_JerrycanHauler   backpack, 90 slots. Spawns: 4 on the map, Industrial and Farm.
  AF_Cape             cape worn in the belt slot. Spawns: 6 on the map, Village and Hunting.
  AF_VestPack         vest-style backpack, 60 slots. Spawns: 4 on the map, Hunting and Military.

Install
  1. Copy Keys\AFItemPack.bikey into your server's keys folder and add @AFItemPack
     to the server's -mod= start parameter.
  2. Open af_itempack_types.xml and paste the <type> entries into your mission's
     db\types.xml, just before the final </types>.
  3. Restart the server.

Notes
  - The usage tags (Industrial, Farm, Village, Hunting, Military) are for Chernarus and Livonia. Other maps may
    use different tag names; match them to your map's cfglimitsdefinition.xml.
  - The jerrycan and shovel that mount on the pack are the vanilla items and
    already spawn.
