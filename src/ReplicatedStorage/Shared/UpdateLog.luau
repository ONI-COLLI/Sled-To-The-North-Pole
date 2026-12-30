--!strict
-- Лог обновлений: что нового в игре, новое сверху. Показывает UpdatesUI.
-- Новая запись — таблицей в начало, Id на 1 больше прежнего: по нему у кнопки загорается NEW, пока игрок не прочитал.
-- Писать по-английски и коротко: в шрифте игры нет русских букв. Только то, что игрок заметит сам.
export type Entry = { Id: number, Date: string, Title: string, Lines: {string} }

local LOG: {Entry} = {
	{ Id = 5, Date = "Dec 31", Title = "SCENES ON THE ROAD", Lines = {
		"A short scene with your own crew at the first road block",
		"Everyone votes to skip a scene",
		"Dynamite hurts the one who throws it. Throw it and run",
		"Tracks really roll now",
		"Look at a sled part to read what it does",
		"New Year countdown in the lobby and in the shops",
	} },
	{ Id = 4, Date = "Dec 30", Title = "TWO LIVES", Lines = {
		"Two lives for a trip. Lose both and you fly on as a snow ghost",
		"A medkit from a rare dungeon brings a ghost back",
		"Easy, Medium, Hard and Endless trips",
		"Every road block has its own house, trail and beasts",
		"Sled parts wear out and can break for good",
		"Frozen friends sit in a block of ice. Look at them to warm them up",
	} },
	{ Id = 3, Date = "Dec 29", Title = "NEW YEAR GIFTS", Lines = {
		"Find gifts on the road, in houses and under trees, then bring them to a camp",
		"Gifts buy the New Year role, sled and skin",
		"A guide for your first trip",
		"New painted look for the menus and the loading screen",
	} },
	{ Id = 2, Date = "Dec 28", Title = "THE ROAD FIGHTS BACK", Lines = {
		"Knife ridge, torn road, snow rivers, tilted road and the black cloud",
		"A road block every 12 km",
		"Two fires melt an ice wall for good",
	} },
	{ Id = 1, Date = "Dec 27", Title = "REACH THE POLE", Lines = {
		"Trips are saved in camps. Come back any day and ride on",
		"New shops in the lobby: see roles and sleds up close",
	} },
}
return LOG
