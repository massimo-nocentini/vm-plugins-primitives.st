Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Packages-Support' }
String class >> caseInsensitiveOrderForPackageOverrides [
	"CaseInsensitiveOrder: the table through which the comparisons of strings that ignore the case map the characters below 256 (VMPrimitivePackageOverrides class>>#foldCase:table:)"

	^ CaseInsensitiveOrder
]
