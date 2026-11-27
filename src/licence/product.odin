// What galerie's licence is to the toolkit's licence package (gt:licence, docs/licence.md): its name in the payload,
// its key's tag, what its signatures cover, its file and its edition. The program checks with it (licence.odin),
// galerietool signs and checks with it (`galerietool licence`), and the licence Worker has the same values (its
// products/galerie.jsonc).
package galerie_licence

import licence "gt:licence"

PRODUCT :: licence.Product{
	name           = "galerie",
	title          = "Galerie",
	version_tag    = "GALERIE1",
	sign_context   = "galerie-licence-v1\n",
	file_extension = ".galerielicence",
	// (`galerietool licence keygen` made the pair; its private half is in secrets/production.yaml)
	public_key     = "NBrENYMnyenEMnWpST9pFu3VdNd9hVIx47NLZjX9hsk",
	// (the development pair: its seed is public on purpose, galerietool's dev_seed)
	dev_public_key = "RHa0CyzWRbWUAMzznyUoi09r5ZhvP7duS6zjEb2k-EU",
	editions       = {0 = {id = "supporter", title = "Supporter"}},
}
