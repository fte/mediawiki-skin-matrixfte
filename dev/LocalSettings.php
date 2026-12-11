<?php

// Configuration du wiki de test local (voir dev/compose.yaml).
// Fichier de développement uniquement : ne pas réutiliser en production.

// Port publié par le Makefile (PORT=…), 8080 par défaut.
$wgServer = getenv( 'MW_SERVER' ) ?: 'http://localhost:8080';
$wgScriptPath = '';

$wgDBtype = 'mysql';
// Apple container n'a pas de DNS entre conteneurs : le Makefile passe l'IP.
$wgDBserver = getenv( 'MW_DB_HOST' ) ?: 'db';
$wgDBname = 'matrix_wiki';
$wgDBuser = 'matrix';
$wgDBpassword = 'matrix';

$wgSitename = 'Matrix dev';
$wgMetaNamespace = 'Matrix_dev';
$wgLanguageCode = 'fr';

// Valeurs factices : un wiki de test n'a pas besoin de secret robuste.
$wgSecretKey = '3f2b9a1c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5e6f708192a3b4c5d6e7f8';
$wgUpgradeKey = 'matrix-dev';

$wgEnableEmail = false;
$wgEnableUserEmail = false;
$wgPasswordSender = 'wiki@example.org';

// Affiche les erreurs PHP et SQL pendant le développement du skin.
$wgShowExceptionDetails = true;
$wgShowDBErrorBacktrace = true;

wfLoadSkin( 'Matrix' );
$wgDefaultSkin = 'matrix';
$wgFavicon = "{$wgScriptPath}/skins/Matrix/resources/favicon.svg";
