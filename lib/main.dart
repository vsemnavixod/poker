import 'package:flutter/material.dart';
import 'dart:math'; // Потрібен для сортування

// --- 1. ENUMS ТА МОДЕЛІ ---

enum Suit { hearts, diamonds, clubs, spades }
enum Rank { two, three, four, five, six, seven, eight, nine, ten, jack, queen, king, ace }
enum Difficulty { easy, medium, hard }
enum HandRank { highCard, onePair, twoPair, threeOfAKind, straight, flush, fullHouse, fourOfAKind, straightFlush, royalFlush }
enum GameStage { preflop, flop, turn, river, showdown }
enum BetLevel { small, medium, large }
enum PlayerAction { fold, call, raise, check }

class Card {
  final Suit suit;
  final Rank rank;
  Card({required this.suit, required this.rank});

  // ⭐️ НОВИЙ ГЕТТЕР: Повертає шлях до зображення карти
  String get imagePath {
    String suitStr = suit.toString().split('.').last; // "hearts", "spades"
    String rankStr;

    // Мапуємо enum Rank на назви ваших файлів
    switch (rank) {
      case Rank.ace:   rankStr = 'A'; break;
      case Rank.king:  rankStr = 'K'; break;
      case Rank.queen: rankStr = 'Q'; break;
      case Rank.jack:  rankStr = 'J'; break;
      case Rank.ten:   rankStr = '10'; break;
      case Rank.nine:  rankStr = '09'; break;
      case Rank.eight: rankStr = '08'; break;
      case Rank.seven: rankStr = '07'; break;
      case Rank.six:   rankStr = '06'; break;
      case Rank.five:  rankStr = '05'; break;
      case Rank.four:  rankStr = '04'; break;
      case Rank.three: rankStr = '03'; break;
      case Rank.two:   rankStr = '02'; break;
    }

    // Переконайтеся, що ваші файли називаються caме так
    // напр. 'card_hearts_05.png' або 'card_spades_A.png'
    return 'assets/card_${suitStr}_${rankStr}.png';
  }
}

class Deck {
  List<Card> cards = [];
  Deck() {
    for (var suit in Suit.values) {
      for (var rank in Rank.values) { cards.add(Card(suit: suit, rank: rank)); }
    }
    shuffle();
  }
  void shuffle() { cards.shuffle(); }
  Card deal() {
    if (cards.isEmpty) {
      cards = [];
      for (var suit in Suit.values) { for (var rank in Rank.values) { cards.add(Card(suit: suit, rank: rank)); } }
      shuffle();
    }
    return cards.removeLast();
  }
}

// --- НОВИЙ КЛАС РЕЗУЛЬТАТУ (ДЛЯ ПОРІВНЯННЯ КІКЕРІВ) ---
class HandResult implements Comparable<HandResult> {
  final HandRank rank;
  final List<int> cardRanks; // 5 карт, що складають руку, відсортовані за важливістю

  HandResult({required this.rank, required this.cardRanks});

  @override
  int compareTo(HandResult other) {
    if (rank.index != other.rank.index) {
      return rank.index.compareTo(other.rank.index);
    }
    // ВИПРАВЛЕННЯ: Переконуємося, що обидва списки мають 5 елементів
    for (int i = 0; i < 5; i++) {
      if (cardRanks[i] != other.cardRanks[i]) {
        return cardRanks[i].compareTo(other.cardRanks[i]);
      }
    }
    return 0; // Повна нічия
  }

  String get rankName => rank.toString().split('.').last;
}


/// -----------------------------------------------------------------
/// 🃏 КЛАС ОЦІНЮВАЧА РУК (ПОВНІСТЮ ПЕРЕПИСАНИЙ ДЛЯ КІКЕРІВ)
/// -----------------------------------------------------------------
class HandEvaluator {

  // --- ДОПОМІЖНІ МЕТОДИ ДЛЯ AI (Дро) ---
  Map<Rank, int> _getRankCounts(List<Card> cards) {
    var counts = <Rank, int>{};
    for (var card in cards) { counts[card.rank] = (counts[card.rank] ?? 0) + 1; }
    return counts;
  }
  Map<Suit, int> _getSuitCounts(List<Card> cards) {
    var counts = <Suit, int>{};
    for (var card in cards) { counts[card.suit] = (counts[card.suit] ?? 0) + 1; }
    return counts;
  }
  bool _hasFlushDraw(List<Card> sevenCards) {
    var suitCounts = _getSuitCounts(sevenCards);
    for (var count in suitCounts.values) { if (count == 4) { return true; } }
    return false;
  }
  bool _hasStraightDraw(List<Card> sevenCards) {
    var uniqueRankIndices = sevenCards.map((c) => c.rank.index).toSet().toList();
    uniqueRankIndices.sort();
    int consecutive = 1;
    for (int i = uniqueRankIndices.length - 1; i > 0; i--) {
      if (uniqueRankIndices[i] == uniqueRankIndices[i - 1] + 1) {
        consecutive++;
        if (consecutive == 4) { return true; }
      } else { consecutive = 1; }
    }
    bool hasAce = uniqueRankIndices.contains(Rank.ace.index);
    if (hasAce) {
      if (uniqueRankIndices.contains(Rank.two.index) && uniqueRankIndices.contains(Rank.three.index) && uniqueRankIndices.contains(Rank.four.index)) return true;
      if (uniqueRankIndices.contains(Rank.king.index) && uniqueRankIndices.contains(Rank.queen.index) && uniqueRankIndices.contains(Rank.jack.index)) return true;
    }
    return false;
  }

  // --- ГОЛОВНИЙ МЕТОД ОЦІНКИ ---
  HandResult evaluateHand(List<Card> sevenCards) {
    sevenCards.sort((a, b) => b.rank.index.compareTo(a.rank.index));
    var rankCounts = _getRankCounts(sevenCards);
    var suitCounts = _getSuitCounts(sevenCards);

    // --- Перевірка на Флеш (і Стріт/Рояль Флеш) ---
    Suit? flushSuit;
    suitCounts.forEach((suit, count) { if (count >= 5) { flushSuit = suit; } });

    if (flushSuit != null) {
      List<Card> flushCards = sevenCards.where((c) => c.suit == flushSuit).toList();
      var straightResult = _findStraightRanks(flushCards);
      if (straightResult.isNotEmpty) {
        if (straightResult.first == Rank.ace.index) { // Royal Flush (A,K,Q,J,T)
          return HandResult(rank: HandRank.royalFlush, cardRanks: straightResult);
        }
        return HandResult(rank: HandRank.straightFlush, cardRanks: straightResult);
      }
      return HandResult(rank: HandRank.flush, cardRanks: flushCards.map((c) => c.rank.index).toList().sublist(0, 5));
    }

    // --- Перевірка на Каре (Four of a Kind) ---
    List<int> quads = _findGroups(rankCounts, 4);
    if (quads.isNotEmpty) {
      List<int> kickers = _getKickers(sevenCards, exclude: quads);
      return HandResult(rank: HandRank.fourOfAKind, cardRanks: [quads.first, quads.first, quads.first, quads.first, kickers.first]);
    }

    // --- Перевірка на Фул-Хаус (Full House) ---
    List<int> triples = _findGroups(rankCounts, 3);
    List<int> pairs = _findGroups(rankCounts, 2);

    if (triples.isNotEmpty && pairs.isNotEmpty) {
      return HandResult(rank: HandRank.fullHouse, cardRanks: [triples.first, triples.first, triples.first, pairs.first, pairs.first]);
    }
    if (triples.length >= 2) {
      return HandResult(rank: HandRank.fullHouse, cardRanks: [triples[0], triples[0], triples[0], triples[1], triples[1]]);
    }

    // --- Перевірка на Стріт ---
    var straightRanks = _findStraightRanks(sevenCards);
    if (straightRanks.isNotEmpty) {
      return HandResult(rank: HandRank.straight, cardRanks: straightRanks);
    }

    // --- Перевірка на Трійку (Three of a Kind) ---
    if (triples.isNotEmpty) {
      List<int> kickers = _getKickers(sevenCards, exclude: triples);
      return HandResult(rank: HandRank.threeOfAKind, cardRanks: [triples.first, triples.first, triples.first, ...kickers.sublist(0, 2)]);
    }

    // --- Перевірка на Дві Пари (Two Pair) ---
    if (pairs.length >= 2) {
      List<int> kickers = _getKickers(sevenCards, exclude: pairs);
      return HandResult(rank: HandRank.twoPair, cardRanks: [pairs[0], pairs[0], pairs[1], pairs[1], kickers.first]);
    }

    // --- Перевірка на Одну Пару (One Pair) ---
    if (pairs.isNotEmpty) {
      List<int> kickers = _getKickers(sevenCards, exclude: pairs);
      return HandResult(rank: HandRank.onePair, cardRanks: [pairs.first, pairs.first, ...kickers.sublist(0, 3)]);
    }

    // --- Старша Карта (High Card) ---
    List<int> kickers = _getKickers(sevenCards, exclude: []);
    // ⭐️ ВИПРАВЛЕННЯ RangeError: Переконуємося, що у нас є 5 карт
    while (kickers.length < 5) {
      kickers.add(-1); // Додаємо заповнювач, якщо карт менше 5 (напр. на префлопі)
    }
    return HandResult(rank: HandRank.highCard, cardRanks: kickers.sublist(0, 5));
  }

  List<int> _findGroups(Map<Rank, int> rankCounts, int groupSize) {
    List<int> groups = [];
    rankCounts.forEach((rank, count) {
      if (count == groupSize) { groups.add(rank.index); }
    });
    groups.sort((a, b) => b.compareTo(a));
    return groups;
  }

  List<int> _getKickers(List<Card> sevenCards, {required List<int> exclude}) {
    return sevenCards
        .map((c) => c.rank.index)
        .where((rankIndex) => !exclude.contains(rankIndex))
        .toList();
  }

  List<int> _findStraightRanks(List<Card> cards) {
    var uniqueRanks = cards.map((c) => c.rank.index).toSet().toList();
    uniqueRanks.sort((a, b) => b.compareTo(a));

    if (uniqueRanks.contains(Rank.ace.index) &&
        uniqueRanks.contains(Rank.five.index) &&
        uniqueRanks.contains(Rank.four.index) &&
        uniqueRanks.contains(Rank.three.index) &&
        uniqueRanks.contains(Rank.two.index)) {
      return [Rank.five.index, Rank.four.index, Rank.three.index, Rank.two.index, Rank.ace.index]; // 5, 4, 3, 2, A
    }

    for (int i = 0; i <= uniqueRanks.length - 5; i++) {
      if (uniqueRanks[i] == uniqueRanks[i+1] + 1 &&
          uniqueRanks[i+1] == uniqueRanks[i+2] + 1 &&
          uniqueRanks[i+2] == uniqueRanks[i+3] + 1 &&
          uniqueRanks[i+3] == uniqueRanks[i+4] + 1) {
        return uniqueRanks.sublist(i, i + 5);
      }
    }
    return [];
  }
}

// --- ЛОГІКА БОТА ---


class BotPlayer {
  final HandEvaluator evaluator;
  final Difficulty _difficulty;

  BotPlayer(this.evaluator, this._difficulty);

  int _evaluatePocketStrength(Card card1, Card card2) {
    int rank1 = card1.rank.index;
    int rank2 = card2.rank.index;
    if (rank1 == rank2) {
      if (rank1 >= Rank.jack.index) return 10;
      if (rank1 >= Rank.eight.index) return 9;
      return 7;
    }
    bool isSuited = card1.suit == card2.suit;
    if (isSuited) {
      if (rank1 >= Rank.ten.index && rank2 >= Rank.ten.index) return 8;
      if ((rank1 - rank2).abs() == 1) return 5;
    }
    if (rank1 == Rank.ace.index || rank2 == Rank.ace.index) {
      if (rank1 >= Rank.ten.index || rank2 >= Rank.ten.index) return 6;
    }
    if (rank1 < Rank.seven.index && rank2 < Rank.seven.index) { return 0; }
    return 3;
  }

  Map<String, dynamic> decideAction(
      GameStage stage, Card botCard1, Card botCard2, List<Card> allSevenCards,
      HandResult? currentHandResult, int amountToCall, int pot) {

    double aggressiveFactor = 1.0;
    if (_difficulty == Difficulty.easy) aggressiveFactor = 0.6;
    if (_difficulty == Difficulty.hard) aggressiveFactor = 1.4;

    // --- 1. ЧЕК/БЕТ (amountToCall == 0) ---
    if (amountToCall == 0) {
      if (stage != GameStage.preflop && currentHandResult != null) {
        if (currentHandResult.rank.index >= HandRank.twoPair.index) {
          int raiseAmount = (pot * 0.75 * aggressiveFactor).round();
          return {'action': PlayerAction.raise, 'amount': raiseAmount};
        }
        bool hasDraw = evaluator._hasFlushDraw(allSevenCards) || evaluator._hasStraightDraw(allSevenCards);
        if (hasDraw && aggressiveFactor > 0.8) {
          int raiseAmount = (pot * 0.5 * aggressiveFactor).round();
          return {'action': PlayerAction.raise, 'amount': raiseAmount};
        }
      }
      return {'action': PlayerAction.check};
    }

    // --- 2. КОЛ/РЕЙЗ/ФОЛД (amountToCall > 0) ---
    if (stage == GameStage.preflop) {
      int strength = _evaluatePocketStrength(botCard1, botCard2);
      if (strength >= 9) return {'action': PlayerAction.raise, 'amount': (amountToCall * 3 * aggressiveFactor).round()};
      if (strength >= 5) return {'action': PlayerAction.call};
      if (strength < 2 && (DateTime.now().millisecond % 10) < (3 * aggressiveFactor).round()) { return {'action': PlayerAction.call}; }
      return {'action': PlayerAction.fold};
    } else {
      if (currentHandResult == null) return {'action': PlayerAction.fold};
      HandRank handStrength = currentHandResult.rank;
      bool hasDraw = evaluator._hasFlushDraw(allSevenCards) || evaluator._hasStraightDraw(allSevenCards);

      if (handStrength.index >= HandRank.twoPair.index) {
        if (amountToCall > (pot * 0.75)) { return {'action': PlayerAction.call}; }
        return {'action': PlayerAction.raise, 'amount': amountToCall * 3};
      }
      if (handStrength.index >= HandRank.onePair.index || hasDraw) {
        if (amountToCall > 200 && aggressiveFactor < 1.2) { return {'action': PlayerAction.fold}; }
        return {'action': PlayerAction.call};
      }
      return {'action': PlayerAction.fold};
    }
  }
}


// --- 3. ГОЛОВНІ ВІДЖЕТИ ТА СТАРТ ---

void main() {
  runApp(const PokerApp());
}

class PokerApp extends StatelessWidget {
  const PokerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Flutter Poker',
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.blueGrey,
      ),
      home: const StartScreen(),
    );
  }
}

// -----------------------------------------------------------------
// 5. ЕКРАН ГОЛОВНОГО МЕНЮ
// -----------------------------------------------------------------

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  Difficulty _selectedDifficulty = Difficulty.medium;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Poker'),
        backgroundColor: Colors.blueGrey,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        // ⭐️⭐️ ПОВЕРТАЄМО ФОН ⭐️⭐️
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage("assets/poker_table_background.jpg"),
            fit: BoxFit.cover,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Оберіть складність Бота:',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 30),

              ...Difficulty.values.map((d) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: ElevatedButton(
                  onPressed: () { setState(() { _selectedDifficulty = d; }); },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _selectedDifficulty == d ? Colors.amber : Colors.blueGrey,
                    minimumSize: const Size(250, 50),
                  ),
                  child: Text(
                    d.toString().split('.').last,
                    style: const TextStyle(fontSize: 20, color: Colors.black),
                  ),
                ),
              )).toList(),

              const SizedBox(height: 50),

              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => PokerTableScreen(
                        difficulty: _selectedDifficulty,
                        playerChips: 1000,
                        botChips: 1000,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.play_arrow, size: 30),
                label: const Text('Почати Гру', style: TextStyle(fontSize: 24)),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(250, 60),
                  backgroundColor: Colors.green,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------
// 4. ЕКРАН ПОКЕРНОГО СТОЛУ
// -----------------------------------------------------------------

class PokerTableScreen extends StatefulWidget {
  final Difficulty difficulty;
  final int playerChips;
  final int botChips;

  const PokerTableScreen({
    super.key,
    required this.difficulty,
    required this.playerChips,
    required this.botChips,
  });

  @override
  _PokerTableScreenState createState() => _PokerTableScreenState();
}

class _PokerTableScreenState extends State<PokerTableScreen> {
  // --- Об'єкти гри ---
  Deck _deck = Deck();
  final HandEvaluator _evaluator = HandEvaluator();
  late final BotPlayer _botPlayer;

  // --- Стан гри та фішки ---
  GameStage _currentStage = GameStage.preflop;
  String _gameMessage = "Початок гри.";
  bool _playerTurn = true;
  bool _playerFolded = false;
  bool _botFolded = false;

  late int _playerChips;
  late int _botChips;

  int _pot = 0;
  int _playerBetInRound = 0;
  int _botBetInRound = 0;
  bool _playerWasLastAggressor = false;
  BetLevel _currentLevel = BetLevel.medium;

  final Map<BetLevel, Map<String, int>> _blindAmounts = {
    BetLevel.small: {"sb": 5, "bb": 10},
    BetLevel.medium: {"sb": 10, "bb": 20},
    BetLevel.large: {"sb": 25, "bb": 50},
  };
  bool _isPlayerSmallBlind = true;

  // --- Карти та Рейтинг ---
  Card? _playerCard1;
  Card? _playerCard2;
  Card? _botCard1;
  Card? _botCard2;
  List<Card> _communityCards = [];

  HandResult? _playerHandResult;
  HandResult? _botHandResult;

  // --- Змінні для Слайдера Рейзу ---
  double _raiseSliderValue = 0.0;
  int _minRaise = 0;
  int _maxRaise = 0;


  @override
  void initState() {
    super.initState();
    _playerChips = widget.playerChips;
    _botChips = widget.botChips;
    _botPlayer = BotPlayer(_evaluator, widget.difficulty);
    _dealHand();
  }

  // --- ЛОГІКА ІГРОВОГО ЦИКЛУ ---

  void _dealHand() {
    if (_playerChips <= 0 || _botChips <= 0) return;

    _deck = Deck();

    setState(() {
      _communityCards = [];
      _playerHandResult = null;
      _botHandResult = null;
      _currentStage = GameStage.preflop;
      _playerFolded = false;
      _botFolded = false;
      _pot = 0;
      _playerBetInRound = 0;
      _botBetInRound = 0;

      int smallBlind = _blindAmounts[_currentLevel]!["sb"]!;
      int bigBlind = _blindAmounts[_currentLevel]!["bb"]!;

      _isPlayerSmallBlind = !_isPlayerSmallBlind;

      if (_isPlayerSmallBlind) {
        _playerBetInRound = _takeChips(_playerChips, smallBlind);
        _botBetInRound = _takeChips(_botChips, bigBlind);
        _playerChips -= _playerBetInRound;
        _botChips -= _botBetInRound;
        _playerTurn = true;
        _playerWasLastAggressor = false;
        _gameMessage = "Раунд ${_isPlayerSmallBlind ? 'Ваш МБ' : 'Бот МБ'}. Ваш хід.";
      } else {
        _botBetInRound = _takeChips(_botChips, smallBlind);
        _playerBetInRound = _takeChips(_playerChips, bigBlind);
        _botChips -= _botBetInRound;
        _playerChips -= _playerBetInRound;
        _playerTurn = false;
        _playerWasLastAggressor = true;
        _gameMessage = "Раунд ${_isPlayerSmallBlind ? 'Ваш МБ' : 'Бот МБ'}. Хід бота...";
      }

      _pot = _playerBetInRound + _botBetInRound;

      _playerCard1 = _deck.deal();
      _playerCard2 = _deck.deal();
      _botCard1 = _deck.deal();
      _botCard2 = _deck.deal();

      // ⭐️ ВИПРАВЛЕНО: _updateHandRanks() видалено звідси
      _updateRaiseSlider();

      if (!_playerTurn) {
        Future.delayed(const Duration(milliseconds: 1500), _executeBotTurn);
      }
    });
  }

  int _takeChips(int currentChips, int amount) { return (amount > currentChips) ? currentChips : amount; }

  void _playerAction(PlayerAction action) {
    if (!_playerTurn || _currentStage == GameStage.showdown) return;
    int amountToCall = _botBetInRound - _playerBetInRound;

    setState(() {
      switch (action) {
        case PlayerAction.fold:
          _playerFolded = true;
          _botChips += _pot;
          _endHand("Ви скинули карти. Бот виграв $_pot фішок.");
          break;
        case PlayerAction.check:
          if (amountToCall == 0) {
            _gameMessage = "Ви (Чек). Хід бота...";
            _playerTurn = false;
            // ✅ ВИПРАВЛЕНО ЛОГІКУ "ЗАСТРЯГАННЯ"
            if (_playerWasLastAggressor) {
              Future.delayed(const Duration(milliseconds: 1500), _executeBotTurn);
            } else {
              _progressGameStage();
            }
          } else {
            _gameMessage = "Ви не можете зробити Чек, ставка $_botBetInRound";
          }
          break;
        case PlayerAction.call:
          int callAmount = _takeChips(_playerChips, amountToCall);
          _playerChips -= callAmount;
          _playerBetInRound += callAmount;
          _pot += callAmount;
          _playerTurn = false;

          if (_playerChips <= 0) {
            _gameMessage = "Ви (All-in Call). Розкриваємо карти...";
            Future.delayed(const Duration(milliseconds: 1500), _runShowdown);
          }
          else if (_botBetInRound == _playerBetInRound) {
            _gameMessage = "Ви (Кол).";
            // ✅ ВИПРАВЛЕНО ЛОГІКУ "ЗАСТРЯГАННЯ"
            Future.delayed(const Duration(milliseconds: 500), _progressGameStage);
          }
          else {
            _gameMessage = "Ви (Кол). Хід бота...";
            Future.delayed(const Duration(milliseconds: 1500), _executeBotTurn);
          }
          break;
        case PlayerAction.raise:
          int raiseAmount = _raiseSliderValue.toInt();
          int totalBetRequired = amountToCall + raiseAmount;
          int actualTotalBet = _takeChips(_playerChips, totalBetRequired);
          int actualRaiseAmount = actualTotalBet - amountToCall;
          _playerChips -= actualTotalBet;
          _playerBetInRound += actualTotalBet;
          _pot += actualTotalBet;
          _playerWasLastAggressor = true;
          _gameMessage = "Ви (Рейз $actualRaiseAmount). Хід бота...";
          _playerTurn = false;
          Future.delayed(const Duration(milliseconds: 1500), _executeBotTurn);
          break;
      }
    });
  }

  void _executeBotTurn() {
    if (_playerFolded || _currentStage == GameStage.showdown) return;

    int amountToCall = _playerBetInRound - _botBetInRound;

    // ⭐️ ВИПРАВЛЕНО: _updateHandRanks() викликається тут
    _updateHandRanks();
    List<Card> botSevenCards = [_botCard1!, _botCard2!, ..._communityCards];

    Map<String, dynamic> decision = _botPlayer.decideAction(
        _currentStage, _botCard1!, _botCard2!, botSevenCards, _botHandResult, amountToCall, _pot);
    PlayerAction botAction = decision['action'];

    setState(() {
      switch (botAction) {
        case PlayerAction.fold:
          _botFolded = true;
          _playerChips += _pot;
          _endHand("Бот скинув карти. Ви виграли $_pot фішок!");
          break;
        case PlayerAction.check:
          _gameMessage = "Бот (Чек).";
          // ✅ ВИПРАВЛЕНО ЛОГІКУ "ЗАСТРЯГАННЯ"
          _progressGameStage();
          break;
        case PlayerAction.call:
          int callAmount = _takeChips(_botChips, amountToCall);
          _botChips -= callAmount;
          _botBetInRound += callAmount;
          _pot += callAmount;

          if (_botChips <= 0) {
            _gameMessage = "Бот (All-in Call). Розкриваємо карти...";
            Future.delayed(const Duration(milliseconds: 1500), _runShowdown);
          }
          else if (_playerChips <= 0) {
            _gameMessage = "Бот (Кол). Гравець All-in. Розкриваємо карти...";
            Future.delayed(const Duration(milliseconds: 1500), _runShowdown);
          }
          else if (_botBetInRound == _playerBetInRound) {
            _gameMessage = "Бот (Кол).";
            // ✅ ВИПРАВЛЕНО ЛОГІКУ "ЗАСТРЯГАННЯ"
            Future.delayed(const Duration(milliseconds: 500), _progressGameStage);
          } else {
            _gameMessage = "Бот (Кол). Ваш хід...";
            _playerTurn = true;
          }
          break;
        case PlayerAction.raise:
          int raiseAmount = decision['amount'];
          int totalBetRequired = amountToCall + raiseAmount;
          int actualTotalBet = _takeChips(_botChips, totalBetRequired);
          int actualRaiseAmount = actualTotalBet - amountToCall;
          _botChips -= actualTotalBet;
          _botBetInRound += actualTotalBet;
          _pot += actualTotalBet;
          _playerWasLastAggressor = false;
          _gameMessage = "Бот (Рейз $actualRaiseAmount). Ваш хід...";
          _playerTurn = true;
          break;
      }
      _updateRaiseSlider();
    });
  }

  void _progressGameStage() {
    setState(() { _playerTurn = false; });

    if (_currentStage == GameStage.river) { _runShowdown(); return; }

    setState(() {
      _playerBetInRound = 0;
      _botBetInRound = 0;
      _playerTurn = _isPlayerSmallBlind;
      _playerWasLastAggressor = _isPlayerSmallBlind;

      switch (_currentStage) {
        case GameStage.preflop:
          _communityCards.addAll([_deck.deal(), _deck.deal(), _deck.deal()]); _currentStage = GameStage.flop; break;
        case GameStage.flop:
          _communityCards.add(_deck.deal()); _currentStage = GameStage.turn; break;
        case GameStage.turn:
          _communityCards.add(_deck.deal()); _currentStage = GameStage.river; break;
        default: break;
      }

      _updateHandRanks();
      _updateRaiseSlider();

      _gameMessage = "${_currentStage.toString().split('.').last}. ${_playerTurn ? "Ваш хід." : "Хід бота..."}";
      if (!_playerTurn) {
        Future.delayed(const Duration(milliseconds: 1500), _executeBotTurn);
      } else {
        _playerTurn = true;
      }
    });
  }

  void _runShowdown() {
    setState(() {
      _currentStage = GameStage.showdown;
      _playerTurn = false;
      _gameMessage = "Розкриття карт...";
      int cardsToDeal = 5 - _communityCards.length;
      for (int i = 0; i < cardsToDeal; i++) { _communityCards.add(_deck.deal()); }
      _determineWinner(); // Викликаємо негайно
    });
  }

  void _determineWinner() {
    // 1. Примусово оновлюємо ранги рук з УСІМА картами столу
    List<Card> playerSevenCards = [_playerCard1!, _playerCard2!, ..._communityCards];
    List<Card> botSevenCards = [_botCard1!, _botCard2!, ..._communityCards];

    HandResult finalPlayerResult = _evaluator.evaluateHand(playerSevenCards);
    HandResult finalBotResult = _evaluator.evaluateHand(botSevenCards);

    setState(() {
      // 2. Зберігаємо їх у стані, щоб UI міг їх побачити
      _playerHandResult = finalPlayerResult;
      _botHandResult = finalBotResult;

      // 3. Використовуємо compareTo для визначення переможця (з кікерами)
      int comparison = finalPlayerResult.compareTo(finalBotResult);

      String resultMessage;
      if (comparison > 0) {
        resultMessage = "Ви виграли $_pot фішок з ${finalPlayerResult.rankName}!";
        _playerChips += _pot;
      } else if (comparison < 0) {
        resultMessage = "Бот виграв $_pot фішок з ${finalBotResult.rankName}.";
        _botChips += _pot;
      } else {
        resultMessage = "Нічия! Банк ($_pot) ділиться.";
        _playerChips += (_pot / 2).round();
        _botChips += (_pot / 2).round();
      }
      _endHand(resultMessage);
    });
  }

  void _endHand(String message) {
    setState(() {
      _currentStage = GameStage.showdown;
      _gameMessage = message;
      _playerTurn = false;

      // ✅ ВИПРАВЛЕНО: Рядки, що викликали помилку "final", видалені

      if (_playerChips <= 0) {
        _gameMessage += "\nВАС РОЗІГРАНО! Поверніться у головне меню.";
      } else if (_botChips <= 0) {
        _gameMessage += "\nБОТ ЗБАНКРУТОВАНО! Поверніться у головне меню.";
      } else {
        Future.delayed(const Duration(seconds: 4), () { _dealHand(); });
      }
    });
  }

  void _updateHandRanks() {
    // ⭐️ ВИПРАВЛЕНО: Не оновлюємо, якщо карт ще немає
    if (_playerCard1 == null || _botCard1 == null) return;

    // Оновлюємо, навіть якщо на столі 0 карт (для AI на префлопі)
    List<Card> playerSevenCards = [_playerCard1!, _playerCard2!, ..._communityCards];
    List<Card> botSevenCards = [_botCard1!, _botCard2!, ..._communityCards];
    _playerHandResult = _evaluator.evaluateHand(playerSevenCards);
    _botHandResult = _evaluator.evaluateHand(botSevenCards);
  }

  void _setBetLevel(BetLevel level) {
    setState(() { _currentLevel = level; _gameMessage = "Рівень змінено. Нові блайнди почнуться з наступної роздачі."; });
  }

  void _updateRaiseSlider() {
    int amountToCall = _botBetInRound - _playerBetInRound;
    if (amountToCall < 0) amountToCall = 0;
    int currentBB = _blindAmounts[_currentLevel]!["bb"]!;
    _minRaise = currentBB;
    _maxRaise = _playerChips;
    if (_playerChips <= amountToCall) { _maxRaise = 0; _minRaise = 0; _raiseSliderValue = 0.0; return; }
    if (amountToCall + _minRaise > _maxRaise) { _minRaise = _maxRaise - amountToCall; } // All-in raise
    if (_minRaise < 0) _minRaise = 0;
    if (_minRaise > _maxRaise) { _minRaise = _maxRaise; }
    _raiseSliderValue = _minRaise.toDouble();
  }

  // --- UI ВІДЖЕТИ ---

  @override
  Widget build(BuildContext context) {
    bool canPlayerAct = _playerTurn && _currentStage != GameStage.showdown && _playerChips > 0 && _botChips > 0;
    int amountToCall = _botBetInRound - _playerBetInRound;
    bool canCheck = (amountToCall <= 0);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black.withOpacity(0.5), elevation: 0, title: _buildPotDisplay(), centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).pop(), tooltip: 'Головне меню'),
        actions: [
          TextButton(onPressed: () => _setBetLevel(BetLevel.small), child: Text("S", style: TextStyle(color: _currentLevel == BetLevel.small ? Colors.amber : Colors.white))),
          TextButton(onPressed: () => _setBetLevel(BetLevel.medium), child: Text("M", style: TextStyle(color: _currentLevel == BetLevel.medium ? Colors.amber : Colors.white))),
          TextButton(onPressed: () => _setBetLevel(BetLevel.large), child: Text("L", style: TextStyle(color: _currentLevel == BetLevel.large ? Colors.amber : Colors.white))),
        ],
      ),
      body: Container(
        width: double.infinity, height: double.infinity,
        // ⭐️⭐️ ПОВЕРТАЄМО ФОН ⭐️⭐️
        decoration: const BoxDecoration(
          image: DecorationImage(image: AssetImage("assets/poker_table_background.jpg"), fit: BoxFit.cover),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  _buildChipDisplay("Бот (AI: ${widget.difficulty.name})", _botChips, _botBetInRound),
                  const SizedBox(height: 10),
                  _buildHandDisplay("Рука Бота", [_botCard1, _botCard2], _botHandResult, _botFolded, _currentStage),
                  const SizedBox(height: 20),
                  _buildCommunityCardsWidget(),
                  const SizedBox(height: 20),
                  _buildHandDisplay("Ваша Рука", [_playerCard1, _playerCard2], _playerHandResult, _playerFolded, _currentStage),
                  const SizedBox(height: 10),
                  _buildChipDisplay("Ви", _playerChips, _playerBetInRound),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(10)),
                    child: Text(_gameMessage, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.amber), textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 20),

                  if (canPlayerAct && _maxRaise > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        children: [
                          Text("Рейз: ${_raiseSliderValue.toInt()}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          Slider(
                            value: _raiseSliderValue,
                            min: _minRaise.toDouble(),
                            max: (_maxRaise >= _minRaise) ? _maxRaise.toDouble() : _minRaise.toDouble(),
                            divisions: (_maxRaise - _minRaise > 0) ? (_maxRaise - _minRaise) : 1,
                            label: _raiseSliderValue.toInt().toString(),
                            activeColor: Colors.amber, inactiveColor: Colors.white38,
                            onChanged: (value) { setState(() { _raiseSliderValue = value.round().toDouble(); }); },
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),

                  // --- КНОПКИ ДІЙ ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      ElevatedButton(onPressed: canPlayerAct ? () => _playerAction(PlayerAction.fold) : null, style: ElevatedButton.styleFrom(backgroundColor: Colors.red[800], padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)), child: const Text("Фолд", style: TextStyle(fontSize: 16))),
                      ElevatedButton(onPressed: canPlayerAct ? () => _playerAction(canCheck ? PlayerAction.check : PlayerAction.call) : null, style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[800], padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)), child: Text(canCheck ? "Чек" : "Кол ($amountToCall)", style: const TextStyle(fontSize: 16))),
                      ElevatedButton(onPressed: (canPlayerAct && _playerChips > amountToCall && _maxRaise >= _minRaise) ? () => _playerAction(PlayerAction.raise) : null, style: ElevatedButton.styleFrom(backgroundColor: Colors.green[800], padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)), child: const Text("Рейз", style: TextStyle(fontSize: 16))),
                    ],
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- ДОПОМІЖНІ ВІДЖЕТИ ---

  Widget _buildPotDisplay() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.5), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.amber, width: 2)),
      child: Text('БАНК: $_pot', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
    );
  }

  Widget _buildChipDisplay(String label, int chips, int bet) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          Text("$label: $chips", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          SizedBox(
            height: 20,
            child: (bet > 0)
                ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(10)),
              child: Text("СТАВКА: $bet", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black)),
            )
                : Container(),
          ),
        ],
      ),
    );
  }

  Widget _buildHandDisplay(String title, List<Card?> cards, HandResult? result, bool isFolded, GameStage stage) {
    bool shouldHideCards = (title == "Рука Бота" && stage != GameStage.showdown && !isFolded);

    String rankDescription;
    if (isFolded) { rankDescription = "FOLDED"; }
    else if (shouldHideCards) { rankDescription = "---"; }
    else { rankDescription = result?.rankName ?? "---"; }

    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.white70)),
        Text(rankDescription, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isFolded ? Colors.red : Colors.amber)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildCardWidget(isFolded || shouldHideCards ? null : cards[0]),
            const SizedBox(width: 10),
            _buildCardWidget(isFolded || shouldHideCards ? null : cards[1]),
          ],
        ),
      ],
    );
  }

  Widget _buildCommunityCardsWidget() {
    return Column(
      children: [
        const Text("Стіл", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (index) {
            Card? card = (index < _communityCards.length) ? _communityCards[index] : null;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: _buildCardWidget(card, width: 60, height: 90),
            );
          }),
        ),
      ],
    );
  }

  //  ОНОВЛЕНИЙ ВІДЖЕТ КАРТИ (з зображеннями)
  Widget _buildCardWidget(Card? card, {double width = 80, double height = 120}) {
    bool isCardHidden = (card == null);

    // Визначаємо, який файл зображення використовувати
    String imagePath = isCardHidden
        ? "assets/card_back.png"
        : card!.imagePath; // Використовуємо наш новий геттер 'imagePath'

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.transparent, // Фон тепер прозорий, зображення заповнює все
        borderRadius: BorderRadius.circular(8),
        image: DecorationImage(
          image: AssetImage(imagePath),
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}