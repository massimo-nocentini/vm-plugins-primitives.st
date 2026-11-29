Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Support' }
String class >> caseInsensitiveOrderForOverrides [
	"CaseInsensitiveOrder: the table through which the comparisons of strings that ignore the case map the characters below 256 (VMPrimitiveOverrides class>>#foldCase:table:)"

	^ CaseInsensitiveOrder
]
