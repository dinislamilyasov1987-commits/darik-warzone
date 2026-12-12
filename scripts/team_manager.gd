
extends Node

enum Team {
    BLUE,
    RED
}

var blue_players = []
var red_players = []

const TEAM_SIZE = 5

func add_player(player, team):
    if team == Team.BLUE:
        if blue_players.size() >= TEAM_SIZE:
            return false
        blue_players.append(player)
    else:
        if red_players.size() >= TEAM_SIZE:
            return false
        red_players.append(player)

    return true

func remove_player(player):
    blue_players.erase(player)
    red_players.erase(player)

func get_blue_count():
    return blue_players.size()

func get_red_count():
    return red_players.size()

func is_match_full():
    return blue_players.size() == TEAM_SIZE and red_players.size() == TEAM_SIZE
