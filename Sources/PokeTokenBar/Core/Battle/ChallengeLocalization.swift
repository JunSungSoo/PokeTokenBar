import Foundation

extension L {
    var challengeAllHeal:String {t("전체 회복 · 선발 전원 HP·PP 최대, 부활·상태이상 해제","Full recovery · Team HP/PP, revive and cure","全回復・全員のHP・PP、復活と状態回復","Recuperación total · PS/PP, revivir y curar","Récupération complète · PV/PP, rappel et soin","Recuperação total · PS/PP, reviver e curar","Komplettheilung · Team-KP/AP, Wiederbelebung und Heilung","Полное восстановление команды · ОЗ/ОД, оживление и лечение")}
    var challengeHealFull: String {
        t("선택한 포켓몬 완전 회복 · HP·PP 최대, 부활·상태이상 해제",
          "Fully restore one Pokémon’s HP and PP, revive it, and cure status",
          "選んだ1匹のHP・PPを全回復し、ひんし・状態異常を治す",
          "Restaura todos los PS y PP de un Pokémon, revívelo y cura sus estados",
          "Restaure tous les PV et PP d’un Pokémon, ranime-le et soigne son statut",
          "Restaura todos os PS e PP de um Pokémon, revive e cura seu estado",
          "Füllt KP und AP eines Pokémon auf, belebt es wieder und heilt Statusprobleme",
          "Восстанавливает все ОЗ и ОД одного покемона, оживляет и лечит статус")
    }
    var challengePPFull:String {t("선택한 포켓몬의 기술 4개 PP 최대 회복","Restore all move PP of one Pokémon","選んだ1匹の全技PPを全回復","Recuperar todos los PP de un Pokémon","Tous les PP du Pokémon choisi","Restaurar todos os PP de um Pokémon","Alle AP eines gewählten Pokémon auffüllen","Все ОД всех приёмов выбранного покемона")}
    func challengeBuffReward(_ kind:ChallengeBuffKind)->String {
        switch kind {
        case .attack:return t("팀 전체 공격 +1","Team Attack +1","全員の攻撃 +1","Equipo: Ataque +1","Équipe : Attaque +1","Equipe: Ataque +1","Team: Angriff +1","Команда: Атака +1")
        case .specialAttack:return t("팀 전체 특수공격 +1","Team Sp. Atk +1","全員の特攻 +1","Equipo: At. Esp. +1","Équipe : Atq. Spé. +1","Equipe: At. Esp. +1","Team: Sp.-Ang. +1","Команда: Сп. атака +1")
        case .speed:return t("팀 전체 스피드 +1","Team Speed +1","全員の素早さ +1","Equipo: Velocidad +1","Équipe : Vitesse +1","Equipe: Velocidade +1","Team: Initiative +1","Команда: Скорость +1")
        case .defense:return t("팀 전체 방어 +1","Team Defense +1","全員の防御 +1","Equipo: Defensa +1","Équipe : Défense +1","Equipe: Defesa +1","Team: Verteidigung +1","Команда: Защита +1")
        case .specialDefense:return t("팀 전체 특수방어 +1","Team Sp. Def +1","全員の特防 +1","Equipo: Def. Esp. +1","Équipe : Déf. Spé. +1","Equipe: Def. Esp. +1","Team: Sp.-Vert. +1","Команда: Сп. защита +1")
        case .power:return t("팀 전체 공격·특공 +1","Team Attack/Sp. Atk +1","全員の攻撃・特攻 +1","Equipo: Ataque/At. Esp. +1","Équipe : Attaque/Atq. Spé. +1","Equipe: Ataque/At. Esp. +1","Team: Angriff/Sp.-Ang. +1","Команда: Атака/Сп. атака +1")
        }
    }
    func challengeBuffRemaining(_ kind:ChallengeBuffKind,_ count:Int)->String {
        let suffix=t("남은 \(count)전","\(count) battles left","残り\(count)戦","\(count) combates restantes","Encore \(count) combats","Restam \(count) batalhas","Noch \(count) Kämpfe","Осталось боёв: \(count)")
        return "\(challengeBuffReward(kind)) · \(suffix)"
    }
    var challengeBuffDuration:String {t("다음 3전 지속 · 중복 적용","Lasts 3 battles · Stacks","次の3戦・重複可","Dura 3 combates · Acumulable","Dure 3 combats · Cumulable","Dura 3 batalhas · Acumulável","Gilt 3 Kämpfe · Stapelbar","На 3 боя · Складывается")}

    var challengeSecondGeneration:String {t("2세대","Gen II","第2世代","2.ª generación","2e génération","2ª geração","2. Generation","2-е поколение")}

    var challengeTestNextTrainer:String {t("다음 트레이너 (테스트)","Next trainer (test)","次のトレーナー（テスト）","Siguiente entrenador (prueba)","Dresseur suivant (test)","Próximo treinador (teste)","Nächster Trainer (Test)","Следующий тренер (тест)")}

    var challengeTestData:String {t("테스트 데이터 · 실제 보유 목록의 사본","Test data · Copy of your collection","テストデータ・所持一覧のコピー","Datos de prueba · Copia de tu colección","Données de test · Copie de la collection","Dados de teste · Cópia da coleção","Testdaten · Kopie deiner Sammlung","Тестовые данные · Копия коллекции")}

    var challengeChampionPrize: String {
        t("챌린지 우승 보상", "Challenge champion rewards", "チャレンジ優勝報酬",
          "Recompensas de campeón", "Récompenses du champion", "Recompensas de campeão",
          "Belohnungen für den Sieg", "Награды чемпиона")
    }
    var challengeChampionCurrency: String {
        let amount = Double(ChallengeChampionReward.shopTokens) / 1_000_000_000
        let label = amount.formatted(.number.locale(lang.displayLocale).precision(.fractionLength(1))) + "B"
        return t("상점 재화 \(label)", "\(label) shop currency", "ショップ通貨 \(label)",
                 "\(label) de saldo de tienda", "\(label) de crédit boutique", "\(label) em saldo da loja",
                 "\(label) Shop-Guthaben", "\(label) на покупки в магазине")
    }
    var challengeChampionPokemonHint: String {
        t("최초 진화 단계 한 마리를 선택하세요. 현재 포켓몬이 졸업하면 Lv.1부터 육성을 시작합니다.",
          "Choose a Pokémon in its first stage. It starts at Lv. 1 after your current Pokémon graduates.",
          "進化前の1匹を選んでください。今のポケモンの育成が終わると、Lv. 1から育成できます。",
          "Elige un Pokémon en su primera etapa. Empezará al nivel 1 cuando se gradúe el actual.",
          "Choisissez un Pokémon au premier stade. Il commencera au niveau 1 après la fin de l’élevage en cours.",
          "Escolha um Pokémon no primeiro estágio. Ele começa no nível 1 após a formatura do atual.",
          "Wähle ein Pokémon auf seiner ersten Entwicklungsstufe. Es beginnt auf Level 1 nach Abschluss des aktuellen Trainings.",
          "Выберите покемона на первой стадии. Он начнёт с уровня 1 после окончания тренировки текущего покемона.")
    }
    var challengePrizeClaim: String {
        t("우승 보상 받기", "Claim champion rewards", "優勝報酬を受け取る", "Recibir premios",
          "Recevoir les récompenses", "Receber recompensas", "Belohnungen abholen", "Забрать награды")
    }
    var challengePrizeLater:String {t("나중에 받기","Claim later","あとで受け取る","Recibir después","Recevoir plus tard","Receber depois","Später abholen","Получить позже")}

    var challengeChampion:String {t("챌린지 챔피언","Challenge champion","チャレンジ王者","Campeón del desafío","Champion du défi","Campeão do desafio","Herausforderungs-Champion","Чемпион испытания")}
    var challengeClose:String {t("닫기","Close","閉じる","Cerrar","Fermer","Fechar","Schließen","Закрыть")}

    var challengeTestWin:String {t("즉시 승리 (테스트)","Instant win (test)","即勝利（テスト）","Victoria inmediata (prueba)","Victoire immédiate (test)","Vitória imediata (teste)","Sofortsieg (Test)","Мгновенная победа (тест)")}
    func challengeTrainerAppeared(_ name:String,encounter:String="")->String {
        let scalar=name.components(separatedBy:" (").first?.unicodeScalars.last?.value ?? 0
        let particle=(0xAC00...0xD7A3).contains(scalar) && (scalar-0xAC00)%28 != 0 ? "이":"가"
        switch encounter {
        case "red":
            return t("포켓몬 마스터 \(name)\(particle) 등장했다.","Pokémon Master \(name) appeared!","ポケモンマスターの\(name)が現れた！","¡Ha aparecido el Maestro Pokémon \(name)!","Le Maître Pokémon \(name) apparaît !","O Mestre Pokémon \(name) apareceu!","Pokémon-Meister \(name) erscheint!","Появляется мастер покемонов \(name)!")
        case "blue","lance2":
            return t("챔피언 \(name)\(particle) 등장했다.","Champion \(name) appeared!","チャンピオンの\(name)が現れた！","¡Ha aparecido el Campeón \(name)!","Le Maître \(name) apparaît !","O Campeão \(name) apareceu!","Champ \(name) erscheint!","Появляется чемпион \(name)!")
        case "lorelei","bruno1","agatha","lance1","will","koga2","bruno2","karen":
            return t("사천왕 \(name)\(particle) 등장했다.","Elite Four \(name) appeared!","四天王の\(name)が現れた！","¡Ha aparecido \(name) del Alto Mando!","\(name) du Conseil 4 apparaît !","\(name) da Elite dos Quatro apareceu!","Top-Vier-Mitglied \(name) erscheint!","Появляется \(name) из Элитной четвёрки!")
        default:break
        }
        return t("적 \(name)\(particle) 등장했다.","Enemy \(name) appeared!","敵の\(name)が現れた！","¡Ha aparecido \(name)!","\(name) apparaît !","\(name) apareceu!","Gegner \(name) erscheint!","Появляется противник \(name)!")
    }

    var challengeTitle:String {t("챌린지","Challenge","チャレンジ","Desafío","Défi","Desafio","Herausforderung","Испытание")}
    var challengeEntry:String {t("챌린지 도전","Enter challenge","チャレンジに挑む","Entrar al desafío","Commencer le défi","Entrar no desafio","Herausforderung starten","Начать испытание")}
    func challengeMode(_ mode: BattleMode) -> String {
        if mode == .doubles {
            return t("더블 · 6마리","Doubles · 6 Pokémon","ダブル・6匹","Dobles · 6 Pokémon","Duo · 6 Pokémon","Duplas · 6 Pokémon","Doppel · 6 Pokémon","Парный · 6 покемонов")
        }
        return t("싱글 · 6마리","Singles · 6 Pokémon","シングル・6匹","Individual · 6 Pokémon","Solo · 6 Pokémon","Individual · 6 Pokémon","Einzel · 6 Pokémon","Одиночный · 6 покемонов")
    }
    func challengeRules(_ mode: BattleMode) -> String {
        if mode == .doubles {
            return t("더블 · 6마리 등록 · 4마리 출전 · 14연전 · HP·PP 유지","Doubles · register 6, field 4 · 14 battles · HP and PP carry over","ダブル・6匹登録、4匹出場・14連戦・HPとPPを引き継ぐ","Dobles · registra 6, elige 4 · 14 combates · Conserva PS y PP","Duo · inscris 6, choisis 4 · 14 combats · PV et PP conservés","Duplas · registre 6, escolha 4 · 14 batalhas · PS e PP mantidos","Doppel · 6 anmelden, 4 einsetzen · 14 Kämpfe · KP und AP bleiben erhalten","Парные · регистрация 6, выходят 4 · 14 боёв · ОЗ и ОД сохраняются")
        }
        return t("6대6 싱글 · 27연전 · HP·PP 유지","6v6 singles · 27 battles · HP and PP carry over","6対6シングル・27連戦・HPとPPを引き継ぐ","Individuales 6 contra 6 · 27 combates · Conserva PS y PP","Solo 6 contre 6 · 27 combats · PV et PP conservés","Individual 6 contra 6 · 27 batalhas · PS e PP mantidos","6-gegen-6-Einzel · 27 Kämpfe · KP und AP bleiben erhalten","6 на 6 · 27 боёв · ОЗ и ОД сохраняются")
    }
    var challengeDoublesPreparationHint:String {t("등록한 6마리 중 이번 경기에 출전할 4마리를 순서대로 선택하세요. 도구도 수정할 수 있습니다.","Choose four of your six registered Pokémon in deployment order. You can also change held items.","登録した6匹から今回出場する4匹を順に選んでください。持ち物も変更できます。","Elige cuatro de tus seis Pokémon registrados en orden de salida. Puedes cambiar sus objetos.","Choisis quatre Pokémon sur les six inscrits, dans leur ordre d’entrée. Tu peux modifier leurs objets.","Escolha quatro dos seis Pokémon registrados na ordem de entrada. Você pode mudar os itens.","Wähle vier der sechs registrierten Pokémon in Einsatzreihenfolge. Items können geändert werden.","Выберите четырёх из шести зарегистрированных покемонов в порядке выхода. Предметы можно менять.")}
    var challengeDoubleLeadHint:String {t("첫 두 마리가 선발로 출전합니다. 기절한 포켓몬은 건너뜁니다.","The first two available Pokémon lead. Fainted Pokémon are skipped.","先頭の出場可能な2匹が先発します。ひんしのポケモンは飛ばします。","Salen los dos primeros Pokémon disponibles. Se omiten los debilitados.","Les deux premiers Pokémon disponibles ouvrent le combat. Les Pokémon K.O. sont ignorés.","Os dois primeiros Pokémon disponíveis saem primeiro. Pokémon desmaiados são ignorados.","Die ersten zwei einsatzfähigen Pokémon starten. Besiegte Pokémon werden übersprungen.","Первыми выходят два доступных покемона. Потерявшие сознание пропускаются.")}
    var challengeResume:String {t("이어하기","Continue","続きから","Continuar","Continuer","Continuar","Fortsetzen","Продолжить")}
    var challengeStart:String {t("시작","Start","開始","Empezar","Commencer","Iniciar","Starten","Начать")}
    var challengeNew:String {t("새 도전","New challenge","新しい挑戦","Nuevo desafío","Nouveau défi","Novo desafio","Neue Herausforderung","Новое испытание")}
    var challengeSaveExit:String {t("세이브 후 종료","Save and exit","セーブして終了","Guardar y salir","Sauvegarder et quitter","Salvar e sair","Speichern und beenden","Сохранить и выйти")}
    var challengeNext:String {t("다음","Next","次へ","Siguiente","Suivant","Próximo","Weiter","Далее")}
    var challengeReward:String {t("승리 보상 · 하나를 선택하세요","Victory reward · Choose one","勝利報酬・1つ選ぶ","Recompensa · Elige una","Récompense · Choisis-en une","Recompensa · Escolha uma","Siegesbelohnung · Eine wählen","Награда · Выберите одну")}
    var challengePP:String {t("선택한 기술 PP 3 회복","Restore 3 PP to one move","選んだ技のPPを3回復","Recupera 3 PP de un movimiento","Restaure 3 PP à une capacité","Restaura 3 PP de um golpe","3 AP einer Attacke auffüllen","Восстановить 3 ОД одного приёма")}
    var challengeReplace:String {t("선발 포켓몬 한 마리 교체","Replace one team member","チームの1匹を入れ替える","Sustituye un miembro del equipo","Remplace un membre de l’équipe","Substitui um membro da equipe","Ein Teammitglied austauschen","Заменить одного члена команды")}
    var challengeReplaceHint:String {t("교체된 개체는 이번 도전에 다시 출전할 수 없습니다. 남은 호환 도구는 이어받습니다.","A replaced individual cannot return this run. Compatible remaining gear transfers.","交代した個体は今回再出場できません。対応する残りの道具を引き継ぎます。","El Pokémon sustituido no puede volver en este desafío. Se transfiere su objeto compatible.","Le Pokémon remplacé ne peut plus revenir. Son objet compatible est transféré.","O Pokémon substituído não pode voltar neste desafio. O item compatível é transferido.","Ausgetauschte Pokémon können nicht zurückkehren. Passende verbleibende Items werden übertragen.","Заменённый покемон не сможет вернуться. Совместимый оставшийся предмет передаётся.")}
    var challengeOutgoing:String {t("교체할 포켓몬","Outgoing Pokémon","交代するポケモン","Pokémon que sale","Pokémon à remplacer","Pokémon que sai","Auszuwechselndes Pokémon","Кого заменить")}
    var challengeIncoming:String {t("새로 출전할 포켓몬","Incoming Pokémon","新しく出場するポケモン","Pokémon que entra","Nouveau Pokémon","Pokémon que entra","Neues Pokémon","Новый покемон")}
    var challengeApplyReward:String {t("보상 적용","Apply reward","報酬を適用","Aplicar recompensa","Appliquer la récompense","Aplicar recompensa","Belohnung anwenden","Получить награду")}
    var challengeRewardDone:String {t("보상이 저장되었습니다.","Reward saved.","報酬を保存しました。","Recompensa guardada.","Récompense sauvegardée.","Recompensa salva.","Belohnung gespeichert.","Награда сохранена.")}
    var challengeSkip:String {t("사용 가능한 보상 없음 · 계속","No available reward · Continue","利用できる報酬なし・続ける","Sin recompensas disponibles · Continuar","Aucune récompense disponible · Continuer","Sem recompensa disponível · Continuar","Keine Belohnung verfügbar · Weiter","Нет доступной награды · Продолжить")}
    var challengeCleared:String {t("챌린지 클리어!","Challenge cleared!","チャレンジクリア！","¡Desafío completado!","Défi terminé !","Desafio concluído!","Herausforderung geschafft!","Испытание пройдено!")}
    var challengeLost:String {t("도전 종료 · 새 도전은 처음부터 시작합니다.","Run ended · A new challenge starts from the beginning.","挑戦終了・次は最初からです。","Fin del intento · El siguiente empieza desde el principio.","Défi terminé · Le prochain repart du début.","Tentativa encerrada · A próxima começa do início.","Versuch beendet · Der nächste beginnt von vorne.","Попытка завершена · Новая начнётся с начала.")}
    var challengeSetupHint:String {t("선택한 순서대로 출전합니다. 첫 포켓몬이 선발입니다.","Your selection order is the team order. The first Pokémon leads.","選んだ順に並び、最初のポケモンが先発です。","El orden de selección es el del equipo. El primero abre el combate.","L’ordre de sélection est celui de l’équipe. Le premier commence.","A ordem de seleção define a equipe. O primeiro inicia a batalha.","Die Auswahl bestimmt die Reihenfolge. Das erste Pokémon beginnt.","Порядок выбора определяет команду. Первый покемон выходит первым.")}
    var challengeProblem:String {t("진행할 수 없습니다. 저장된 데이터는 유지됩니다. 다시 시도해 주세요.","Unable to continue. Saved data is preserved. Please try again.","進められません。保存データは保持されています。再試行してください。","No se puede continuar. Se conservan los datos. Vuelve a intentarlo.","Impossible de continuer. La sauvegarde est conservée. Réessaie.","Não foi possível continuar. Os dados salvos foram preservados. Tente novamente.","Fortsetzen nicht möglich. Gespeicherte Daten bleiben erhalten. Bitte erneut versuchen.","Не удалось продолжить. Сохранение не изменено. Попробуйте снова.")}
    var challengeSaved:String {t("도전이 저장되었습니다. 이어하기로 계속할 수 있습니다.","Challenge saved. Use Continue to resume.","保存しました。「続きから」で再開できます。","Desafío guardado. Usa Continuar para retomarlo.","Défi sauvegardé. Choisis Continuer pour reprendre.","Desafio salvo. Use Continuar para retomar.","Herausforderung gespeichert. Mit Fortsetzen weiterspielen.","Испытание сохранено. Выберите «Продолжить».")}
    func challengeRound(_ n:Int,_ total:Int)->String {t("제 \(n)전 / \(total)","Battle \(n) / \(total)","第\(n)戦 / \(total)","Combate \(n) / \(total)","Combat \(n) / \(total)","Batalha \(n) / \(total)","Kampf \(n) / \(total)","Бой \(n) / \(total)")}
}


extension L {
    var challengePreparationHint:String {t("포켓몬을 클릭한 순서로 6마리의 출전 순서가 정해집니다. 다시 누르면 선택이 해제됩니다. 마지막 선택의 상성: 초록 유리 · 빨강 불리. 도구도 수정할 수 있습니다.","Click all six Pokémon in deployment order. Click again to deselect. The last selection highlights opponents: green favorable, red unfavorable. Held items can also be changed.","6匹をクリックした順に出場します。再クリックで解除。最後に選んだポケモンの相性：緑は有利、赤は不利。持ち物も変更できます。","Elige los seis en orden de salida. Pulsa de nuevo para quitar. El último marca rivales: verde favorable, rojo desfavorable. Puedes cambiar objetos.","Clique les six dans l’ordre de sortie, puis à nouveau pour désélectionner. Le dernier choix indique les adversaires : vert favorable, rouge défavorable. Les objets sont modifiables.","Clique nos seis na ordem de entrada. Clique novamente para desmarcar. A última escolha destaca rivais: verde favorável, vermelho desfavorável. Os itens podem ser alterados.","Klicke alle sechs in Einsatzreihenfolge an; erneut klicken hebt die Auswahl auf. Der letzte markiert Gegner: grün günstig, rot ungünstig. Items sind änderbar.","Выберите всех шестерых в порядке выхода. Повторное нажатие отменяет выбор. Последний отмечает соперников: зелёный — преимущество, красный — невыгодно. Предметы можно менять.")}
}
