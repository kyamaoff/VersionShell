#!/bin/dash
#
# DESCRIPTION DES CHOIX D'IMPLÉMENTATION
#
# version.sh est un système de gestion de versions de fichiers en shell (dash)
#
# 1. GESTION DES ERREURS
#
# Le système distingue deux types d'erreurs principales, chacune gérée de manière
# appropriée selon son contexte.
#
# 1.1 Erreurs de syntaxe (validation pré-exécution)
#
# Ces erreurs sont détectées avant l'exécution de la commande, grâce à un système
# de validation basé sur un dictionnaire déclaratif (ARGS_OPTIONS).
#
# Le dictionnaire de validation :
#
# Le dictionnaire ARGS_OPTIONS définit la structure attendue pour chaque commande.
# Ce dictionnaire associe à chaque commande :
# - Le type de paramètre attendu (STRING, INT, NONE)
# - La nature du paramètre (? pour optionnel, absence pour obligatoire)
#
# Processus de validation :
#
# La validation s'effectue en plusieurs étapes :
# 1. Validation du nombre d'arguments : Vérifie que le nombre d'arguments est correct
#    (entre 2 et 3)
# 2. Validation du nom de commande : Vérifie que la commande existe dans le dictionnaire
#    via valid_arg_name()
# 3. Validation du fichier : Vérifie que le fichier existe et est lisible via readable_file()
# 4. Validation de l'option : Vérifie que l'option correspond au type attendu via
#    valid_arg_option()
#
# Avantages de cette approche :
# - La structure des commandes est centralisée dans une seule variable
# - Ajouter une nouvelle commande nécessite uniquement de modifier ARGS_OPTIONS
# - Les erreurs sont détectées avant toute exécution coûteuse
# - Toutes les commandes suivent le même processus de validation mis à part la
#   commande --help qui est considéré hors cadre
#
# 1.2 Erreurs d'exécution
#
# Ces erreurs surviennent pendant l'exécution d'une commande, lors d'opérations sur
# le système de fichiers ou de manipulation des versions.
#
# Gestion centralisée via execute_command() :
#
# La fonction execute_command() centralise la gestion des codes de retour des commandes.
# Chaque commande retourne un code de retour spécifique qui est ensuite converti vers
# un code de sortie système et un message d'erreur approprié.
#
# Exemple de gestion d'erreur pour la commande add :
# - Code de retour 0 → succès
# - Code 1 → erreur générale (exit 1)
# - Code 2 → arguments invalides (exit 2)
# - Code 3 → fichier déjà versionné (exit 3)
# - Code 4 → erreur de permissions (exit 4)
# - Code 5 → erreur système (exit 5)
#
# Chaque commande implémente sa propre logique de gestion d'erreurs internes, puis
# retourne un code standardisé qui est interprété par execute_command().
#
# 2. CHOIX DES CODES DE RETOUR
#
# Structure hiérarchique des codes :
# - 0 : Succès
# - 1 : Erreur générale (échec d'opération non spécifique)
# - 2 : Erreur d'arguments/usage (mauvaise utilisation de la commande)
# - 3 : Erreur de validation contextuelle (fichier non versionné, version inexistante, etc.)
# - 4 : Erreur de permissions (lecture/écriture refusée)
# - 5 : Erreur système (problèmes d'infrastructure : création de répertoire, etc.)
#
# Justification des codes :
# Cette convention permet une distinction claire entre erreurs utilisateur (2, 3) et
# erreurs système (4, 5), est compatible avec les conventions Unix, facilite la
# scriptabilité, et documente implicitement la nature de l'erreur.
#
# 3. ARCHITECTURE MODULAIRE
#
# Le code est organisé en modules fonctionnels clairs, chacun avec une responsabilité
# bien définie.
#
# 3.1 Structure modulaire :
#
# Fonctions utilitaires :
# - Opérations sur les chemins (get_filename, get_parent_dir, get_version_dir)
# - Vérifications de base (is_versioned, readable_file, writable_file)
# - Validation de données (check_int, check_string, in_range)
# - Gestion des erreurs (error_exit, usage_error, warn_error)
#
# Fonctions de validation :
# - Validation des commandes (valid_arg_name)
# - Validation des options (valid_arg_option)
# - Utilisation du dictionnaire ARGS_OPTIONS pour une validation déclarative
#
# Fonctions d'initialisation :
# - Création du dépôt de versions (init_version_repo)
# - Création de la première version (create_initial_version)
# - Gestion des fichiers de log (create_log_file)
#
# Fonctions de gestion des versions :
# - Calcul des numéros de version (get_next_version_number)
# - Création de nouvelles versions (create_new_version)
# - Restauration de versions (restore_version)
# - Suppression de versions (delete_versions_after)
#
# Fonctions de gestion des logs :
# - Ajout de messages de log (add_log_msg)
# - Suppression de lignes de log (delete_log_lines)
#
# Commandes principales :
# Chaque commande métier est isolée dans sa propre fonction :
# - add_command, commit_command, amend_command
# - checkout_command, diff_command, log_command
# - reset_command, rm_command
#
# Fonction d'exécution centralisée :
# - execute_command() : Point d'entrée unique qui orchestre l'exécution et la
#   gestion d'erreurs
#
# 3.2 Avantages de cette modularité :
#
# Réutilisabilité :
# Les fonctions utilitaires peuvent être utilisées par plusieurs commandes, évitant
# la duplication de code.
#
# Extensibilité :
# Ajouter une nouvelle commande nécessite :
# 1. Ajouter l'entrée dans ARGS_OPTIONS
# 2. Créer la fonction *_command()
# 3. Ajouter le cas dans execute_command()
# Les fonctions utilitaires existantes peuvent être réutilisées.
#
# Cette architecture modulaire avec validation déclarative et gestion d'erreurs
# centralisée permet un code maintenable, extensible et robuste, tout en restant
# simple à comprendre et à déboguer.

showHelp() {
    echo 'Usage:
        ./version.sh --help
        ./version.sh <command> FILE [OPTION]
        where <command> can be: add amend checkout|co commit|ci diff log reset rm

        ./version.sh add FILE MESSAGE
            Add FILE under versioning with the initial log message MESSAGE

        ./version.sh commit|ci FILE MESSAGE
            Commit a new version of FILE with the log message MESSAGE

        ./version.sh amend FILE MESSAGE
            Modify the last registered version of FILE, or (inclusive) its log message

        ./version.sh checkout|co FILE [NUMBER]
            Restore FILE in the version NUMBER indicated, or in the
            latest version if there is no number passed in argument

        ./version.sh diff FILE
            Displays the difference between FILE and the last committed version

        ./version.sh log FILE
            Displays the logs of the versions already committed

        ./version.sh reset FILE NUMBER
            Restores FILE in the version NUMBER indicated and
            deletes the versions of number strictly superior to NUMBER

        ./version.sh rm FILE
            Deletes all versions of a file under versioning';
}

#NEEDED_OPTIONS_FOR_ARGS: dictionnaire qui associe à chaque option le type du paramètre complémentaire de cette option
# INT : entier
# STRING : chaîne de caractère
# NONE : aucun paramètre
# ?TYPE : paramètre optionel

# Si le type est STRING, il peut y avoir un 3 éme champ : exclusion, qui est une expression régulière à exclure
ARGS_OPTIONS="add:STRING;commit:STRING;ci:STRING;amend:STRING;checkout:?INT;co:?INT;diff:NONE;log:NONE;reset:INT;rm:NONE"


################################################################################
#                        FONCTIONS UTILITAIRES                                 #
################################################################################

# get_filename file
# Extrait le nom du fichier sans son chemin
# args :
#   file/$1 : FILE
# retour :
#   1 : échec
#   0 : réussite (affiche le nom du fichier sur stdout)
get_filename() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 1
    fi
    basename "$1"
    return 0
}

# get_parent_dir file
# Obtient le dossier parent de file
# args :
#   file/$1 : FILE
# retour :
#   1 : échec
#   0 : réussite + affiche le chemin du répertoire parent sur stdout
get_parent_dir() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 1
    fi
    dirname "$1"
    return 0
}

# get_version_dir file
# Obtient le chemin du répertoire .version pour un fichier donné
# args :
#   file/$1 : FILE
# retour :
#   1 : échec
#   0 : réussite (affiche le chemin .version sur stdout)
get_version_dir() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 1
    fi

    local PARENT_DIR=$(get_parent_dir "$1")
    if [ $? -ne 0 ]; then
        return 1
    fi
    
    echo "$PARENT_DIR/.version"
    return 0
}

# is_versioned file
# Vérifie si un fichier est déjà versionné dans le dossier .version présent dans le dossier parent de file
# args :
#   file/$1 : FILE
# retour :
#   0 : si le fichier est déjà versionné
#   1 : si il n'est pas encore versionné
#   2 : si la commande échoue
is_versioned() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILENAME VERSION_DIR 

    FILENAME=$(get_filename "$1") || return 2
    VERSION_DIR=$(get_version_dir "$1") || return 2

    if [ ! -d "$VERSION_DIR" ]; then
        return 1
    fi

    if [ -f "$VERSION_DIR/$FILENAME.1" ]; then
        return 0
    else
        return 1
    fi
}

# error_exit exit_code msg
# Arrête avec un message d'erreur écrit sur la sortie standard et un code de retour spécifique
# args :
#   $1/exit_code : int [0-255]
#   $2/msg : string
error_exit() {
    echo "[ERROR]: $2" >&2
    exit $1
}

# usage_error msg [exit_code]
# Affiche un message d'utilisation et quitte le programme
# args :
#   $1 : message à afficher
#   $2 : code de sortie (optionnel, défaut 2)
usage_error() {
    local msg="$1"
    local code="${2:-2}"  # 2 par défaut pour erreur d'utilisation
    error_exit "$code" "$msg.\nEnter \"./version.sh --help\" for more information."
}

# warn_error msg
# Affiche un message d'erreur mais ne quitte pas le programme
# args :
#   $1 : message
warn_error() {
    echo "[WARNING]: $1" >&2
}

# readable_file file
# Vérifie si l'argument passé est un fichier et que la permission de lecture est présente
# args:
#   file/$1 : FILE
# retour :
#   0 : réussite
#   1 : échec
#   2 : commande invalide
readable_file() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE="$1"
    if [ -f "$FILE" ] && [ -r "$FILE" ]; then
        return 0
    fi

    return 1
}

# writable_file file
# Vérifie si l'argument passé est un fichier et que la permission d'écriture est présente
# args:
#   file/$1 : FILE
# retour :
#   0 : réussite
#   1 : échec
#   2 : commande invalide
writable_file() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

   local FILE="$1"

    if [ -f "$FILE" ] && [ -w "$FILE" ]; then
        return 0
    fi
    return 1
}

# in_range value min max
# Vérifie si value est compris entre min et max (inclus)
# args :
#   value/$1 : entier à tester
#   min/$2   : borne minimale
#   max/$3   : borne maximale
# return :
#   0 : value est compris entre min et max
#   1 : value hors limites
#   2 : arguments invalides
in_range() {
    local value min max

    value="$1"
    min="$2"
    max="$3"

    if [ $# -ne 3 ]; then
        return 2
    fi

    if [ "$value" -ge "$min" ] && [ "$value" -le "$max" ]; then
        return 0
    else
        return 1
    fi
}

# check_int value [min max]
# Vérifie que value est un entier et éventuellement qu'il est compris entre min et max
# args :
#   value/$1 : valeur à tester
#   min/$2   : borne minimale (optionnel)
#   max/$3   : borne maximale (optionnel)
# return :
#   0 : valeur valide
#   1 : valeur invalide
#   2 : arguments invalides
check_int() {
    local value="$1"

    if [ -z "$value" ]; then
        return 2
    fi

    if ! echo "$value" | grep -Eq '^-?[0-9]+$'; then
        return 1
    fi

    if [ $# -eq 3 ]; then
        in_range "$value" "$2" "$3"
        return $?
    fi

    return 0
}

# check_string str exclusion? 
# Détermine si la chaîne de caractère est une chaîne non vide est non remplie uniquement d'espace et si elle respecte l'expression rationelle exclusion
# args :
#   str/$1 : any
#   exclusion/$2 : regex
# retour :
#   0 : si le programme réussi
#   1 : si le programme échoue
#   2 : si les arguments sont invalides
check_string() {
    if [ $# -lt 1 ] || [ $# -gt 2 ]; then
        return 2;
    fi

    if [ -z "$1" ] || echo "$1" | grep -Eq '^[[:space:]]*$'; then
        return 1;
    fi

    if [ -n  "$2" ]; then
        echo "$2"
        if echo "$1" | grep -Eq "$2"; then
            return 1;
        fi
    fi

    return 0;
}



################################################################################
#                            FONCTIONS DE VALIDATION                           #
################################################################################


# valid_arg arg
# Renvoie si un paramètre est contenu dans la liste des paramètre acceptable ARGS_OPTIONS
# args :
#   arg/$1 : any
# retour :
#   0 : réussite
#   1 : échec
#   2 : arguments invalides
valid_arg_name() {
    if [ $# -ne 1 ];then
        return 2;
    fi

    local SAVE_IFS CMD CMD_NAME
    SAVE_IFS=$IFS;
    IFS=';';

    for CMD in $ARGS_OPTIONS; do
        CMD_NAME=$(echo "$CMD" | cut -d: -f1);
        if [ "$1" = "$CMD_NAME" ]; then
            IFS=$SAVE_IFS
            return 0;
        fi
    done;

    IFS=$SAVE_IFS;
    return 1;
}

## valid_arg_option cmd option
# Vérifie qu'une option est valide pour la commande
# args :
#   cmd/$1    : nom de la commande
#   option/$2 : valeur de l'option (peut être vide si type NONE ou optionnel)
# return :
#   0 : réussite
#   1 : option obligatoire manquante
#   2 : mauvais usage / arguments invalides
#   3 : commande non trouvée
#   4 : option non attendue (NONE)
#   5 : type inconnu
#   6 : int invalide
#   7 : string invalide
valid_arg_option() {

    local cmd option LINE REQUIRED_OPTION OPTIONAL TYPE
    cmd="$1"
    option="$2"

    if [ "$#" -ne 2 ] || [ -z "$cmd" ]; then
        return 2
    fi

    LINE=$(echo "$ARGS_OPTIONS" | tr ';' '\n' | grep -m1 "^$cmd:")
    if [ -z "$LINE" ]; then
        return 3
    fi

    REQUIRED_OPTION=$(echo "$LINE" | cut -d: -f2)

    case "$REQUIRED_OPTION" in 
        \?*)
            OPTIONAL=1
            TYPE=${REQUIRED_OPTION#\?}
            ;;
        *)
            OPTIONAL=0
            TYPE=$REQUIRED_OPTION
            ;;
    esac

    case "$TYPE" in
        STRING)
            if [ "$OPTIONAL" -eq 1 ] && [ -z "$option" ]; then
                return 0
            fi
            if [ -z "$option" ]; then
                return 1  # option obligatoire manquante
            fi
            if ! check_string "$option"; then
                return 7  # string invalide
            fi
            return 0
            ;;
        INT)
            if [ "$OPTIONAL" -eq 1 ] && [ -z "$option" ]; then
                return 0
            fi
            if [ -z "$option" ]; then
                return 1  # option obligatoire manquante
            fi
            if ! check_int "$option"; then
                return 6  # int invalide
            fi
            return 0
            ;;
        NONE)
            if [ -n "$option" ]; then
                return 4  # option non attendue
            fi
            return 0
            ;;
        *)
            return 5  # type inconnu
            ;;
    esac
}


################################################################################
#                     FONCTIONS D'INITIALISATION                               #
################################################################################

# init_version_repo parent_dir
# Créer le dossier .version dans le dossier parent_dir passer en paramètre uniquement si il n'est pas déjà présent
# args :
#   parent_dir/$1 : DIR
# retour :
#   0 : réussite (dossier .version créé ou déjà existant)
#   1 : échec (impossible de créer .version)
#   2 : commande invalide
init_version_repo() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local VERSION_DIR="$1/.version"

    if [ -d "$VERSION_DIR" ]; then
        return 0
    fi 

    if mkdir "$VERSION_DIR" 2>/dev/null; then
        return 0
    else
        return 1
    fi 
}

# create_initial_version file
# Cette fonction crée la première version de file dans .version 
# soit : file.1 et file.latest (copies identiques)
# PRÉSUPPOSE que le dossier .version est DÉJÀ créé (sinon échec)
# ATTENTION : elle ne vérifie pas si le fichier est DÉJÀ versionné, pour cela appeler : is_versioned file
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite (création de file.1 et file.latest dans .version)
#   1 : échec (impossible d'initialiser le fichier file dans .version)
#   2 : commande invalide
create_initial_version() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi 

    local FILE FILENAME VERSION_DIR 
    FILE="$1"
    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2

    if [ ! -d "$VERSION_DIR" ]; then
        return 1
    fi

    cp "$FILE" "$VERSION_DIR/$FILENAME.1" || return 1
    cp "$FILE" "$VERSION_DIR/$FILENAME.latest" || return 1

    return 0
}

# create_log_file file
# Crée le fichier .log pour un fichier versionné (si inexistant)
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite (créé ou déjà existant)
#   1 : échec
create_log_file() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 1
    fi

    local FILENAME VERSION_DIR LOG_FILE

    FILENAME=$(get_filename "$1") || return 1
    VERSION_DIR=$(get_version_dir "$1") || return 1
    LOG_FILE="$VERSION_DIR/$FILENAME.log"

    if [ -f "$LOG_FILE" ]; then
        return 0
    fi

    touch "$LOG_FILE" || return 1
    return 0
}

################################################################################
#                     FONCTIONS DE GESTION DES VERSIONS                        #
################################################################################

# get_next_version_number file
# Calcule le numéro de la prochaine version
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite (affiche le numéro sur stdout)
#   1 : échec
get_next_version_number() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 1
    fi
    
    local FILENAME VERSION_DIR VERSION_COUNT NEXT
    FILENAME=$(get_filename "$1") || return 1
    VERSION_DIR=$(get_version_dir "$1") || return 1
    
    VERSION_COUNT=$(ls -1 "$VERSION_DIR/$FILENAME".[0-9]* 2>/dev/null | wc -l)
    NEXT=$((VERSION_COUNT + 1))
    
    echo "$NEXT"
    return 0
}

# create_new_version file
# Crée une nouvelle version du fichier file dans le répertoire .version
# PRÉSUPPOSE que le fichier est DÉJÀ versionné (sinon échec)
# Crée un patch .N entre .latest et la nouvelle version, puis met à jour .latest
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite
#   1 : échec (fichier non versionné ou erreur)
#   2 : commande invalide
create_new_version() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE FILENAME VERSION_DIR NEXT_VERSION DIFF_EXIT

    FILE="$1"
    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2

    if ! is_versioned "$FILE"; then
        return 1
    fi

    NEXT_VERSION=$(get_next_version_number "$FILE") || return 1

    diff -u "$VERSION_DIR/$FILENAME.latest" "$FILE" > "$VERSION_DIR/$FILENAME.$NEXT_VERSION"
    DIFF_EXIT=$?
    if [ $DIFF_EXIT -eq 2 ]; then
        return 1
    fi
    
    cp "$FILE" "$VERSION_DIR/$FILENAME.latest" || return 1

    return 0
}

# restore_version file version_number
# Reconstruit une version spécifique en appliquant les patchs successifs
# PRÉSUPPOSE que le fichier est versionné et que version_number existe
# args :
#   file/$1 : FILE
#   version_number/$2 : INT
# retour :
#   0 : réussite
#   1 : échec
restore_version() {
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
        return 1
    fi

    local FILE VERSION_NUMBER FILENAME VERSION_DIR TEMP_FILE i

    FILE="$1"
    VERSION_NUMBER="$2"
    FILENAME=$(get_filename "$FILE") || return 1
    VERSION_DIR=$(get_version_dir "$FILE") || return 1
    TEMP_FILE="/tmp/${FILENAME}.$$"

    cp "$VERSION_DIR/$FILENAME.1" "$TEMP_FILE" || return 1

    i=2
    while [ "$i" -le "$VERSION_NUMBER" ]; do
        if ! patch -s "$TEMP_FILE" "$VERSION_DIR/$FILENAME.$i" 2>/dev/null; then
            rm -f "$TEMP_FILE"
            return 1
        fi
        i=$((i + 1))
    done

    cp "$TEMP_FILE" "$FILE" || {
        rm -f "$TEMP_FILE"
        return 1
    }

    rm -f "$TEMP_FILE"
    return 0
}

# delete_versions_after file version_number
# Supprime tous les fichiers de version strictement supérieurs à version_number
# args :
#   file/$1 : FILE
#   version_number/$2 : INT
# retour :
#   0 : réussite
#   1 : échec
delete_versions_after() {
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
        return 1
    fi

    local FILE VERSION_NUMBER FILENAME VERSION_DIR i CURRENT_VERSION
    FILE="$1"
    VERSION_NUMBER="$2"

    FILENAME=$(get_filename "$FILE") || return 1
    VERSION_DIR=$(get_version_dir "$FILE") || return 1

    CURRENT_VERSION=$(get_next_version_number "$FILE") || return 1
    CURRENT_VERSION=$((CURRENT_VERSION - 1))

    i=$((VERSION_NUMBER + 1))
    while [ "$i" -le "$CURRENT_VERSION" ]; do
        rm -f "$VERSION_DIR/$FILENAME.$i" 2>/dev/null || return 1
        i=$((i + 1))
    done

    return 0
}

################################################################################
#                            FONCTIONS UTILES AUX LOGS                         #
################################################################################

# add_log_msg file message
# Ajoute une entrée de log avec date RFC-5322
# Nettoie automatiquement le message (trim espaces)
# args :
#   file/$1 : FILE
#   message/$2 : STRING
# retour :
#   0 : réussite
#   1 : échec
add_log_msg() {
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
        return 1
    fi

    local FILE MESSAGE FILENAME VERSION_DIR LOG_FILE CLEANED_MSG DATE_STR

    FILE="$1"
    MESSAGE="$2"

    FILENAME=$(get_filename "$FILE") || return 1
    VERSION_DIR=$(get_version_dir "$FILE") || return 1
    LOG_FILE="$VERSION_DIR/$FILENAME.log"

    create_log_file "$FILE" || return 1

    CLEANED_MSG=$(echo "$MESSAGE" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    DATE_STR=$(date -R)

    echo "$DATE_STR \"$CLEANED_MSG\"" >> "$LOG_FILE" || return 1

    return 0
}

# delete_log_lines file n
# Supprime les n dernières lignes du fichier .log
# args :
#   file/$1 : FILE
#   n/$2 : INT (nombre de lignes à supprimer)
# retour :
#   0 : réussite
#   1 : échec
delete_log_lines() {
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
        return 1
    fi

    local FILE N FILENAME VERSION_DIR LOG_FILE TOTAL_LINES KEEP_LINES TEMP_FILE
    FILE="$1"
    N="$2"

    FILENAME=$(get_filename "$FILE") || return 1
    VERSION_DIR=$(get_version_dir "$FILE") || return 1
    LOG_FILE="$VERSION_DIR/$FILENAME.log"

    if [ ! -f "$LOG_FILE" ]; then
        return 1
    fi

    TOTAL_LINES=$(wc -l < "$LOG_FILE")
    KEEP_LINES=$((TOTAL_LINES - N))

    if [ "$KEEP_LINES" -le 0 ]; then
        return 1
    fi

    TEMP_FILE="/tmp/${FILENAME}.log.$$"
    head -n "$KEEP_LINES" "$LOG_FILE" > "$TEMP_FILE" || return 1
    mv "$TEMP_FILE" "$LOG_FILE" || return 1

    return 0
}

################################################################################
#                              COMMANDES PRINCIPALES                           #
################################################################################

# add_command FILE MSG
# Versionne le fichier file dans le dossier .version associé (dans le même répertoire parent)
# Crée le dossier .version si non présent
# Vérifie que file n'est pas déjà versionné
# PRÉSUPPOSE que file est un fichier régulier valide
# args :
#   FILE/$1 : FILE
#   MSG/$2 : STRING
# retour :
#   0 : réussite
#   1 : erreur générale (impossible de versionner file)
#   2 : commande invalide (arguments, etc.)
#   3 : file déjà versionné
#   4 : erreur de permissions
#   5 : erreur de système
add_command() {
    if [ $# -ne 2 ] || [ -z "$1" ]; then
        return 2
    fi

    local MSG FILE PARENT_DIR

    MSG="$2"
    FILE="$1"
    PARENT_DIR=$(get_parent_dir "$FILE") || return 2
    
    init_version_repo "$PARENT_DIR" || return 5

    if is_versioned "$FILE"; then
        return 3
    fi
    
    create_initial_version "$FILE" || return 1
    
    add_log_msg "$FILE" "$MSG" || return 1

    return 0
}

# commit_command FILE MSG
# Crée une nouvelle version du fichier s'il a été modifié
# Affiche le numéro de la nouvelle version commitée
# Ne fait rien si le fichier est identique à la dernière version
# args :
#   FILE/$1 : FILE
#   MSG/$2 : STRING
# retour :
#   0 : réussite (nouvelle version ou aucun changement)
#   1 : erreur générale (fichier non versionné ou erreur)
#   2 : commande invalide
#   3 : fichier non versionné
#   4 : erreur de permissions
commit_command() {
    if [ $# -ne 2 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE FILENAME VERSION_DIR NEXT_VERSION MSG
    MSG="$2"
    FILE="$1"
    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2

    if ! is_versioned "$FILE"; then
        return 3
    fi

    if cmp -s "$FILE" "$VERSION_DIR/$FILENAME.latest"; then
        echo "Nothing to commit: file is identical to the last version"
        return 0
    fi

    NEXT_VERSION=$(get_next_version_number "$FILE") || return 1

    create_new_version "$FILE" || return 1
    echo "Committed a new version: $NEXT_VERSION"

    add_log_msg "$FILE" "$MSG" || return 1
    return 0
}

# diff_command file
# Affiche la différence entre la version actuelle et la dernière version commitée
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite (diff affichée ou fichiers identiques)
#   1 : erreur générale
#   2 : commande invalide
#   3 : fichier non versionné
diff_command() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE FILENAME VERSION_DIR DIFF_EXIT

    FILE="$1"

    if ! is_versioned "$FILE"; then
        return 3
    fi

    FILENAME=$(get_filename "$FILE") || return 1
    VERSION_DIR=$(get_version_dir "$FILE") || return 1

    diff -u "$VERSION_DIR/$FILENAME.latest" "$FILE"
    DIFF_EXIT=$?

    if [ "$DIFF_EXIT" -eq 2 ]; then
        return 1
    fi

    return 0
}

# rm_command file
# Supprime toutes les versions de file présentes dans le dossier .version
# Demande confirmation à l'utilisateur
# Supprime le répertoire .version s'il devient vide
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite (fichier supprimé ou annulation)
#   1 : impossible de supprimer les versions de file
#   2 : commande invalide
#   3 : fichier non versionné
rm_command() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE FILENAME VERSION_DIR ANSWER
    FILE="$1"

    if ! is_versioned "$FILE"; then
        return 3
    fi

    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2
    
    echo -n "Are you sure you want to delete \"$FILE\" from versioning ? (yes/no) "
    read ANSWER
    
    if [ "$ANSWER" != "yes" ]; then
        echo "Nothing done."
        return 0
    fi
    
    rm -f "$VERSION_DIR/$FILENAME".* 2>/dev/null || return 1
    
    if [ -z "$(ls -A "$VERSION_DIR" 2>/dev/null)" ]; then
        rmdir "$VERSION_DIR" 2>/dev/null
    fi
    
    echo "\"$FILE\" is not under versioning anymore"
    
    return 0
}

# checkout_command file [version_number]
# Restaure le fichier file à la version version_number (ou latest si absent)
# PRÉSUPPOSE que le fichier est DÉJÀ versionné (sinon échec)
# args :
#   file/$1 : FILE
#   version_number/$2 : INT (optionnel)
# retour :
#   0 : réussite (restauration effectuée)
#   1 : fichier non versionné ou erreur
#   2 : commande invalide
#   3 : impossible d'écrire sur file
#   4 : version demandée inexistante
checkout_command() {
    if [ $# -lt 1 ] || [ $# -gt 2 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE VERSION_NUMBER FILENAME VERSION_DIR LATEST_VERSION
    FILE="$1"
    VERSION_NUMBER="$2"

    if ! is_versioned "$FILE"; then
        return 1
    fi

    if ! writable_file "$FILE"; then
        return 3
    fi

    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2

    if [ -z "$VERSION_NUMBER" ]; then
        cp "$VERSION_DIR/$FILENAME.latest" "$FILE" || return 1
        echo "Checked out to the latest version"
        return 0
    fi

    if ! check_int "$VERSION_NUMBER" 1; then
        return 2
    fi

    LATEST_VERSION=$(get_next_version_number "$FILE") || return 1
    LATEST_VERSION=$((LATEST_VERSION - 1))

    if [ "$VERSION_NUMBER" -lt 1 ] || [ "$VERSION_NUMBER" -gt "$LATEST_VERSION" ]; then
        return 4
    fi

    if [ "$VERSION_NUMBER" -eq "$LATEST_VERSION" ]; then
        cp "$VERSION_DIR/$FILENAME.latest" "$FILE" || return 1
    else
        restore_version "$FILE" "$VERSION_NUMBER" || return 1
    fi

    echo "Checked out version: $VERSION_NUMBER"
    return 0
}

# log_command file
# Affiche les logs des versions avec numérotation
# args :
#   file/$1 : FILE
# retour :
#   0 : réussite
#   1 : fichier non versionné ou log inexistant
#   2 : commande invalide
log_command() {
    if [ $# -ne 1 ] || [ -z "$1" ]; then
        return 2
    fi

    local FILE FILENAME VERSION_DIR LOG_FILE
    FILE="$1"

    if ! is_versioned "$FILE"; then
        return 1
    fi

    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2
    LOG_FILE="$VERSION_DIR/$FILENAME.log"

    if [ ! -f "$LOG_FILE" ]; then
        return 1
    fi

    nl -s " : " "$LOG_FILE"

    return 0
}

# amend_command file message
# Modifie la dernière version commitée du fichier et/ou son message de log
# Met à jour le fichier .latest avec le contenu actuel du fichier
# Met à jour le message de log de la dernière version
# args :
#   file/$1 : FILE
#   message/$2 : STRING
# retour :
#   0 : réussite
#   1 : fichier non versionné ou erreur
#   2 : commande invalide
#   3 : impossible d'écrire sur file
amend_command() {
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
        return 2
    fi

    local FILE MESSAGE FILENAME VERSION_DIR LATEST_VERSION
    FILE="$1"
    MESSAGE="$2"

    if ! is_versioned "$FILE"; then
        return 1
    fi

    if ! writable_file "$FILE"; then
        return 3
    fi

    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2

    LATEST_VERSION=$(get_next_version_number "$FILE") || return 1
    LATEST_VERSION=$((LATEST_VERSION - 1))

    if [ "$LATEST_VERSION" -lt 1 ]; then
        return 1
    fi

    # Mettre à jour le fichier .latest avec le contenu actuel
    cp "$FILE" "$VERSION_DIR/$FILENAME.latest" || return 1

    # Supprimer la dernière ligne du log (le dernier message)
    delete_log_lines "$FILE" 1 || return 1

    # Ajouter le nouveau message de log
    add_log_msg "$FILE" "$MESSAGE" || return 1

    echo "Latest version amended: $LATEST_VERSION"
    return 0
}

# reset_command file version_number
# Restaure le fichier à la version indiquée et supprime les versions supérieures
# Supprime également les logs correspondants
# Demande confirmation si des versions sont supprimées
# args :
#   file/$1 : FILE
#   version_number/$2 : INT
# retour :
#   0 : réussite
#   1 : fichier non versionné ou erreur
#   2 : commande invalide
#   3 : impossible d'écrire sur file
#   4 : version inexistante
reset_command() {
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
        return 2
    fi

    local FILE VERSION_NUMBER FILENAME VERSION_DIR LATEST_VERSION VERSIONS_TO_DELETE ANSWER
    FILE="$1"
    VERSION_NUMBER="$2"

    if ! is_versioned "$FILE"; then
        return 1
    fi

    if ! check_int "$VERSION_NUMBER" 1; then
        return 2
    fi

    if ! writable_file "$FILE"; then
        return 3
    fi

    FILENAME=$(get_filename "$FILE") || return 2
    VERSION_DIR=$(get_version_dir "$FILE") || return 2

    LATEST_VERSION=$(get_next_version_number "$FILE") || return 1
    LATEST_VERSION=$((LATEST_VERSION - 1))

    if [ "$VERSION_NUMBER" -lt 1 ] || [ "$VERSION_NUMBER" -gt "$LATEST_VERSION" ]; then
        return 4
    fi

    if [ "$VERSION_NUMBER" -eq "$LATEST_VERSION" ]; then
        cp "$VERSION_DIR/$FILENAME.latest" "$FILE" || return 1
        echo "Reset to the latest version"
        return 0
    fi

    VERSIONS_TO_DELETE=$((LATEST_VERSION - VERSION_NUMBER))

    echo -n "Are you sure you want to reset \"$FILE\" to version $VERSION_NUMBER ? (yes/no): "
    read ANSWER

    if [ "$ANSWER" != "yes" ]; then
        echo "Nothing done."
        return 0
    fi

    if [ "$VERSION_NUMBER" -eq "$LATEST_VERSION" ]; then
        cp "$VERSION_DIR/$FILENAME.latest" "$FILE" || return 1
    else
        restore_version "$FILE" "$VERSION_NUMBER" || return 1
    fi

    cp "$FILE" "$VERSION_DIR/$FILENAME.latest" || return 1

    delete_versions_after "$FILE" "$VERSION_NUMBER" || return 1

    delete_log_lines "$FILE" "$VERSIONS_TO_DELETE" || return 1

    echo "Reset to version: $VERSION_NUMBER"

    return 0
}


################################################################################
#                         FONCTION D'EXÉCUTION DES COMMANDES                  #
################################################################################

# execute_command cmd file option
# Exécute la commande appropriée et gère les codes d'erreur
# Affiche les messages d'erreur et quitte avec le bon code
# args :
#   cmd/$1 : STRING (nom de la commande)
#   file/$2 : FILE (nom du fichier)
#   option/$3 : STRING (option de la commande)
# retour :
#   exit 0 : réussite
#   exit 1 : erreur générale
#   exit 2 : erreur d'arguments/usage
#   exit 3 : erreur de validation (fichier non versionné, etc.)
#   exit 4 : erreur de permissions
#   exit 5 : erreur de système
execute_command() {
    local cmd="$1"
    local file="$2"
    local option="$3"
    local exit_code

    case "$cmd" in
        add)
            add_command "$file" "$option"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to add file to versioning" ;;
                2) error_exit 2 "Invalid arguments for add command" ;;
                3) error_exit 3 "File is already under versioning" ;;
                4) error_exit 4 "Permission denied" ;;
                5) error_exit 5 "System error: cannot create version directory" ;;
                *) error_exit 1 "Unknown error during add operation" ;;
            esac
            ;;
        commit|ci)
            commit_command "$file" "$option"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to commit file version" ;;
                2) error_exit 2 "Invalid arguments for commit command" ;;
                3) error_exit 3 "File is not under versioning" ;;
                4) error_exit 4 "Permission denied" ;;
                *) error_exit 1 "Unknown error during commit operation" ;;
            esac
            ;;
        amend)
            amend_command "$file" "$option"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to amend file version" ;;
                2) error_exit 2 "Invalid arguments for amend command" ;;
                3) error_exit 3 "File is not under versioning" ;;
                4) error_exit 4 "Permission denied: cannot write to file" ;;
                *) error_exit 1 "Unknown error during amend operation" ;;
            esac
            ;;
        checkout|co)
            checkout_command "$file" "$option"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to checkout file version" ;;
                2) error_exit 2 "Invalid arguments for checkout command" ;;
                3) error_exit 3 "File is not under versioning" ;;
                4) error_exit 4 "Permission denied: cannot write to file" ;;
                5) error_exit 5 "Version does not exist" ;;
                *) error_exit 1 "Unknown error during checkout operation" ;;
            esac
            ;;
        diff)
            diff_command "$file"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to show file differences" ;;
                2) error_exit 2 "Invalid arguments for diff command" ;;
                3) error_exit 3 "File is not under versioning" ;;
                *) error_exit 1 "Unknown error during diff operation" ;;
            esac
            ;;
        log)
            log_command "$file"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to show file log" ;;
                2) error_exit 2 "Invalid arguments for log command" ;;
                3) error_exit 3 "File is not under versioning or log does not exist" ;;
                *) error_exit 1 "Unknown error during log operation" ;;
            esac
            ;;
        reset)
            reset_command "$file" "$option"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to reset file version" ;;
                2) error_exit 2 "Invalid arguments for reset command" ;;
                3) error_exit 3 "File is not under versioning" ;;
                4) error_exit 4 "Permission denied: cannot write to file" ;;
                5) error_exit 5 "Version does not exist" ;;
                *) error_exit 1 "Unknown error during reset operation" ;;
            esac
            ;;
        rm)
            rm_command "$file"
            exit_code=$?
            case $exit_code in
                0) exit 0 ;;
                1) error_exit 1 "Failed to remove file from versioning" ;;
                2) error_exit 2 "Invalid arguments for rm command" ;;
                3) error_exit 3 "File is not under versioning" ;;
                *) error_exit 1 "Unknown error during remove operation" ;;
            esac
            ;;
        *)
            error_exit 2 "Unknown command: $cmd"
            ;;
    esac
}

################################################################################
#                                     MAIN                                     #
################################################################################

# On renomme les variables ainsi pour éviter les conflits avec 
# les variables présentent dans les fonctions
MAIN_COMMAND="$1"
MAIN_FILE="$2"
MAIN_OPTION="$3"

################################################################################
#                           Validation des arguments                           #
################################################################################
# Cette section prends en charge la validation de la commande entrer           #
# pour toute commande:                                                         #
#   1. Afficher le help                                                        #
#   2. Vérification du  nombre d'arguments                                     #
#   3. Vérification de l'existence de la commande                              #
#   4. Vérification du fichier                                                 #
#   5. Validation des options de la commande                                   #
################################################################################

if [ $# -eq 1 ] && [ "$MAIN_COMMAND" = '--help' ];then
    showHelp
    return 0;
fi

if [ $# -lt 2 ]; then
    usage_error "Not enough arguments"
fi

if [ $# -gt 3 ]; then 
    usage_error "To much arguments"
fi 

if ! valid_arg_name "$MAIN_COMMAND"; then
    usage_error "The command \"$MAIN_COMMAND\" does not exist"
fi

if ! readable_file "$MAIN_FILE"; then
    usage_error "\"$MAIN_FILE\" is not a regular file or read permission is not granted" 
fi

valid_arg_option "$MAIN_COMMAND" "$MAIN_OPTION"
case "$?" in
    0) ;;
    1) usage_error "Required option missing for command \"$MAIN_COMMAND\"" ;;
    2) usage_error "Invalid usage of valid_arg_option" ;;
    3) usage_error "Command \"$MAIN_COMMAND\" not found" ;;
    4) usage_error "No option expected for command \"$MAIN_COMMAND\", but \"$MAIN_OPTION\" provided" ;;
    5) error_exit "Unknown type for command \"$MAIN_COMMAND\" in ARGS_OPTIONS" ;;
    6) usage_error "Invalid integer value \"$MAIN_OPTION\" for command \"$MAIN_COMMAND\"" ;;
    7) usage_error "Invalid string value \"$MAIN_OPTION\" for command \"$MAIN_COMMAND\"" ;;
    *) warn_error "Unexpected error validating option \"$MAIN_OPTION\" for command \"$MAIN_COMMAND\"" ;;
esac


# Execute command with error handling
execute_command "$MAIN_COMMAND" "$MAIN_FILE" "$MAIN_OPTION"

