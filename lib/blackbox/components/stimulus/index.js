// Export all controllers from the vidwall engine

import MasonryController from "./masonry_controller"
import WallController from "./wall_controller"

// Export controllers as an array of objects with name and module properties
export const vidwallControllers = [
	{ name: "masonry", module: { default: MasonryController } },
	{ name: "wall", module: { default: WallController } }
]

console.log("✅ Vidwall Engine controllers exported!")
