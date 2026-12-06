import pytest

from game import PokerGame
from metrics import MetricsStore


@pytest.mark.parametrize("main_tied,side_pot,expected_amounts,expected_wins,expected_ties,expected_biggest", [
    (False, True, [300, 200, 0], [1, 1, 0], [0, 0, 0], [300, 200, 0]),
    (True, True, [150, 350, 0], [0, 1, 0], [1, 0, 0], [0, 200, 0]),
    (True, False, [150, 150, 0], [0, 0, 0], [1, 1, 0], [0, 0, 0]),
])
def test_distinguishes_independent_pot_wins_from_ties(
    tmp_path, main_tied, side_pot, expected_amounts, expected_wins, expected_ties, expected_biggest,
):
    store = MetricsStore(tmp_path / "stats.json")
    game = PokerGame(3, metrics_store=store, analysis_depth="off", casino_program_enabled=False)
    try:
        game.hand_in_progress = True
        game.dealer_position = 2
        contributions = [100, 200, 200] if side_pot else [100, 100, 100]
        for player, contribution in zip(game.players, contributions):
            player.reset_for_next_round()
            player.chips = 0
            player.total_committed = player.current_bet = contribution
        game.community_cards = [(13, "hearts"), (12, "hearts"), (11, "hearts"), (10, "hearts"), (2, "clubs")]
        game.players[0].hand = [(14, "spades" if main_tied else "hearts"), (3, "clubs")]
        game.players[1].hand = [(14, "diamonds"), (4, "clubs")]
        game.players[2].hand = [(8, "clubs"), (8, "diamonds")]
        game.pot = sum(contributions)
        game._opening_chips = {player.name: amt for player, amt in zip(game.players, contributions)}

        game.determine_winner()

        assert [p.chips for p in game.players] == expected_amounts
        assert [p.wins for p in game.players] == expected_wins
        assert [p.ties for p in game.players] == expected_ties
        stats = [store.snapshot()["players"][p.name] for p in game.players]
        assert [p["hands_won"] for p in stats] == expected_wins
        assert [p["hands_tied"] for p in stats] == expected_ties
        assert [p["biggest_pot_won"] for p in stats] == expected_biggest
        winner = next(e for e in game.events_since() if e["type"] == "winner")
        assert winner["split"] == main_tied
        assert winner["separate_pot_awards"] == side_pot
        presentation = game.state_snapshot()["presentation"]
        assert presentation["recap"]["separate_pot_awards"] == side_pot
        if side_pot:
            assert presentation["lower_third"]["headline"] == "Main and side pots awarded"
        assert list(winner["payouts"].values()) == expected_amounts
        assert ("Main and side pots awarded" in winner["message"]) == side_pot
    finally:
        game.close()
