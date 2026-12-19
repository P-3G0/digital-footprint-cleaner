/// Curated provider-owned routes only. Never launch email evidence as a
/// deletion destination and never submit a deletion request automatically.
enum RemovalRouteKind { direct, settings, guide, untested }

class RemovalRoute {
  const RemovalRoute({
    required this.url,
    required this.kind,
    required this.note,
    this.helpUrl,
    this.requiresCaution = false,
  });
  final String url;
  final RemovalRouteKind kind;
  final String note;
  final String? helpUrl;
  final bool requiresCaution;

  String get label => switch (kind) {
    RemovalRouteKind.direct => 'Apri procedura di eliminazione account',
    RemovalRouteKind.settings => 'Apri impostazioni per eliminare l’account',
    RemovalRouteKind.guide => 'Apri istruzioni ufficiali di eliminazione',
    RemovalRouteKind.untested => 'Prova collegamento alla chiusura',
  };
}

/// Published links reviewed 2026-12-19. Direct means a closure-specific URL,
/// not that login or deletion has been tested. Untested means the candidate
/// provider-owned URL could not be independently retrieved.
const removalRoutes = <String, RemovalRoute>{
  'spotify.com': RemovalRoute(
    url: 'https://www.spotify.com/account/close/',
    kind: RemovalRouteKind.direct,
    note: 'Avvia la chiusura dell’account Spotify, non solo il piano Premium.',
    helpUrl: 'https://support.spotify.com/it/article/how-can-i-close-my-spotify-account/',
  ),
  'linkedin.com': RemovalRoute(
    url: 'https://www.linkedin.com/psettings/account-management/close-action-needed',
    kind: RemovalRouteKind.direct,
    note: 'Apre la procedura Chiudi account. Verifica prima di quale profilo si tratta.',
    helpUrl: 'https://www.linkedin.com/help/linkedin/answer/a1379064?lang=it',
  ),
  'google.com': RemovalRoute(
    url: 'https://myaccount.google.com/deleteaccount',
    kind: RemovalRouteKind.direct,
    note: 'Attenzione: riguarda l’intero Account Google, inclusi Gmail, Drive e altri servizi associati. Non revoca soltanto un accesso. Controlla l’identità e salva i dati necessari.',
    helpUrl: 'https://support.google.com/accounts/answer/32046?hl=it',
    requiresCaution: true,
  ),
  'microsoft.com': RemovalRoute(
    url: 'https://go.microsoft.com/fwlink/?linkid=2272280',
    kind: RemovalRouteKind.direct,
    note: 'Chiude l’account Microsoft personale, non soltanto un’app. Controlla email, acquisti e servizi collegati.',
    helpUrl: 'https://support.microsoft.com/it-it/accounts-billing/manage/how-to-close-your-microsoft-account',
    requiresCaution: true,
  ),
  'facebook.com': RemovalRoute(
    url: 'https://accountscenter.facebook.com/personal_info/account_ownership_and_control/deletion_and_deactivation',
    kind: RemovalRouteKind.settings,
    note: 'Centro gestione account Meta: scegli il profilo Facebook corretto, poi Eliminazione. Il percorso richiede l’accesso e non è stato collaudato con un account.',
  ),
  'instagram.com': RemovalRoute(
    url: 'https://accountscenter.instagram.com/personal_info/account_ownership_and_control/deletion_and_deactivation/',
    kind: RemovalRouteKind.untested,
    note: 'Percorso sul dominio Instagram. Non è stato possibile verificare la pagina dopo l’accesso. Se si apre il centro, seleziona il profilo Instagram e l’opzione Elimina account.',
  ),
  'amazon.com': RemovalRoute(
    url: 'https://www.amazon.com/privacy/data-deletion',
    kind: RemovalRouteKind.direct,
    note: 'Apre la richiesta di chiusura del tuo account Amazon e di cancellazione dei dati.',
    helpUrl: 'https://digprjsurvey.amazon.com/csad/help/node/GDK92DNLSGWTV6MP',
  ),
  'amazon.it': RemovalRoute(
    url: 'https://www.amazon.it/privacy/data-deletion',
    kind: RemovalRouteKind.untested,
    note: 'Percorso italiano della chiusura Amazon, non verificabile senza accesso. Se non funziona, cerca la voce Chiudi il tuo account Amazon.',
    helpUrl: 'https://digprjsurvey.amazon.com/csad/help/node/GDK92DNLSGWTV6MP',
  ),
  'netflix.com': RemovalRoute(
    url: 'https://www.netflix.com/account/security',
    kind: RemovalRouteKind.settings,
    note: 'Nella sezione Sicurezza, scegli Elimina account. Controlla il tuo abbonamento prima di confermare.',
    helpUrl: 'https://help.netflix.com/it/node/126558',
  ),
  'paypal.com': RemovalRoute(
    url: 'https://www.paypal.com/myaccount/settings/',
    kind: RemovalRouteKind.settings,
    note: 'Opzioni conto: scegli Chiudi il tuo conto. Controlla il saldo e le operazioni in corso.',
    helpUrl: 'https://securepayments.paypal.com/it/cshelp/article/come-faccio-a-chiudere-il-mio-conto-paypal-help247',
    requiresCaution: true,
  ),
  'apple.com': RemovalRoute(
    url: 'https://privacy.apple.com/',
    kind: RemovalRouteKind.settings,
    note: 'Nell’area Dati e privacy puoi chiedere l’eliminazione dell’Account Apple. Controlla dispositivi, acquisti, abbonamenti e dati prima di procedere.',
    helpUrl: 'https://support.apple.com/en-euro/102283',
    requiresCaution: true,
  ),
  'x.com': RemovalRoute(
    url: 'https://twitter.com/settings/deactivate',
    kind: RemovalRouteKind.direct,
    note: 'Avvia la disattivazione di X, che può portare alla rimozione dopo il periodo di attesa. Non riaccedere se intendi completarla.',
    helpUrl: 'https://help.x.com/it/managing-your-account/how-to-deactivate-x-account',
  ),
  'dropbox.com': RemovalRoute(
    url: 'https://www.dropbox.com/account/general',
    kind: RemovalRouteKind.settings,
    note: 'Apri le impostazioni Generale e cerca Elimina account. La posizione può dipendere dal piano.',
    helpUrl: 'https://help.dropbox.com/it-it/account-access/delete-account',
  ),
  'adobe.com': RemovalRoute(
    url: 'https://account.adobe.com/privacy',
    kind: RemovalRouteKind.settings,
    note: 'Dati e privacy: cerca Elimina account Adobe. Controlla gli abbonamenti attivi.',
    helpUrl: 'https://helpx.adobe.com/it/account/individual/manage-your-account/delete-adobe-account.html',
  ),
  'tiktok.com': RemovalRoute(
    url: 'https://support.tiktok.com/en/search?searchTerm=delete+account',
    kind: RemovalRouteKind.guide,
    note: 'Non è disponibile un collegamento web di eliminazione verificato. Nell’app TikTok: Profilo, Menu, Impostazioni e privacy, Account, Disattiva o elimina l’account. Scegli l’eliminazione.',
  ),
  'github.com': RemovalRoute(
    url: 'https://docs.github.com/en/account-and-profile/how-tos/account-management/deleting-your-personal-account',
    kind: RemovalRouteKind.guide,
    note: 'Apri le istruzioni GitHub per eliminare l’account personale. Controlla prima repository e organizzazioni proprietarie.',
  ),
  'reddit.com': RemovalRoute(
    url: 'https://www.reddit.com/settings/account',
    kind: RemovalRouteKind.settings,
    note: 'Apri le impostazioni Account e cerca Delete Account in fondo alla pagina.',
    helpUrl: 'https://support.reddithelp.com/hc/en-us/articles/204579509-How-do-I-delete-my-account',
  ),
  'discord.com': RemovalRoute(
    url: 'https://support.discord.com/hc/it/articles/212500837-Come-eliminare-il-proprio-account-Discord',
    kind: RemovalRouteKind.guide,
    note: 'Apri le istruzioni ufficiali. Prima di eliminare l’account potrebbe essere necessario trasferire i server di cui sei proprietario.',
  ),
  'openai.com': RemovalRoute(
    url: 'https://privacy.openai.com/',
    kind: RemovalRouteKind.settings,
    note: 'Nel portale privacy scegli la richiesta di eliminazione dell’account personale. L’eliminazione riguarda l’account OpenAI.',
    helpUrl: 'https://help.openai.com/it-it/articles/6378407-deleting-your-chatgpt-account',
    requiresCaution: true,
  ),
  'chatgpt.com': RemovalRoute(
    url: 'https://privacy.openai.com/',
    kind: RemovalRouteKind.settings,
    note: 'Nel portale privacy scegli la richiesta di eliminazione dell’account personale. L’eliminazione riguarda l’account OpenAI.',
    helpUrl: 'https://help.openai.com/it-it/articles/6378407-deleting-your-chatgpt-account',
    requiresCaution: true,
  ),
  'ebay.it': RemovalRoute(
    url: 'https://www.ebay.it/help/account/changing-account-settings/closing-account?id=4199',
    kind: RemovalRouteKind.guide,
    note: 'Segui la procedura Chiudere l’account. Verifica prima ordini, pagamenti e controversie aperte.',
  ),
  'pinterest.com': RemovalRoute(
    url: 'https://help.pinterest.com/it/article/deactivate-or-close-your-account',
    kind: RemovalRouteKind.guide,
    note: 'Segui le istruzioni per eliminare l’account, non soltanto disattivarlo.',
  ),
  'snapchat.com': RemovalRoute(
    url: 'https://accounts.snapchat.com/',
    kind: RemovalRouteKind.settings,
    note: 'Nel portale account scegli Elimina il mio account. Dopo la disattivazione la rimozione può richiedere un periodo di attesa.',
    helpUrl: 'https://help.snapchat.com/hc/it/articles/7012328360596-Come-faccio-a-disattivare-o-eliminare-il-mio-account-Snapchat',
  ),
};

RemovalRoute? removalRouteForDomain(String domain) {
  final host = domain.trim().toLowerCase();
  if (host.length > 253 ||
      !RegExp(r'^[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?$').hasMatch(host) ||
      host.split('.').any((label) => label.isEmpty ||
          label.length > 63 || label.startsWith('-') || label.endsWith('-'))) {
    return null;
  }
  RemovalRoute? route;
  var longest = 0;
  for (final entry in removalRoutes.entries) {
    if ((host == entry.key || host.endsWith('.' + entry.key)) &&
        entry.key.length > longest) {
      route = entry.value;
      longest = entry.key.length;
    }
  }
  return route;
}
