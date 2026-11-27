// What galerie is to the toolkit's update package (gt:update, docs/updates.md): its name in the manifests and the
// release's file names, what its signatures cover, and the public half of its update key (`galerietool update keygen`;
// the private half is in secrets/production.yaml and the release workflow's secret UPDATE_SIGNING_KEY).
package galerie_update

import update "gt:update"

PRODUCT :: update.Product{
	name         = "galerie",
	sign_context = "galerie-update-v1\n",
	public_key   = "aj1uvWx_Rs5vNEatWh8w0jzABdSMFTP50ZU9aJNccu4",
}
