Extension { #name : 'MD5' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
MD5 >> initialize [
	"Some magic numbers to get the process started"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): a copy of the literal, which is read-only and shared by every instance, so that the MD5Plugin can update the state of this one (without the copy, every hash fails with the plugin). An MD5 is made only when the VM has the plugin (MD5 class>>#new); MD5NonPrimitive has its own initialize"

	state :=  #[1 35 69 103 137 171 205 239 254 220 186 152 118 84 50 16] copy
]
