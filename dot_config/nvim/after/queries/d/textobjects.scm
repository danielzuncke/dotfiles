; extends

; TODO: update Dlang treesitter grammar so that comments are split correctly by
; /+ open and nestable +/ close
; /* */
; //
; so that surround inner / outer comment can be implemented
; at the moment there is a workaroung with mini.ai and after/d/textobjects.scm

; map highlight capture to text-object capture so that mini.ai can use it
(comment) @comment.outer


; ChatGPT workaround to allow for removing the leading // or surrounding
; /**/ or /++/

; Regular line comment: //
((comment) @comment.inner
  (#lua-match? @comment.inner "^//")
  (#not-lua-match? @comment.inner "^///")
  (#offset! @comment.inner 0 2 0 0))

; Documentation line comment: ///
((comment) @comment.inner
  (#lua-match? @comment.inner "^///")
  (#offset! @comment.inner 0 3 0 0))

; Regular block comment: /* ... */
((comment) @comment.inner
  (#lua-match? @comment.inner "^/%*")
  (#not-lua-match? @comment.inner "^/%*%*")
  (#offset! @comment.inner 0 2 0 -2))

; Documentation block comment: /** ... */
((comment) @comment.inner
  (#lua-match? @comment.inner "^/%*%*")
  (#offset! @comment.inner 0 3 0 -2))

; Regular nested comment: /+ ... +/
((comment) @comment.inner
  (#lua-match? @comment.inner "^/%+")
  (#not-lua-match? @comment.inner "^/%+%+")
  (#offset! @comment.inner 0 2 0 -2))

; Documentation nested comment: /++ ... +/
((comment) @comment.inner
  (#lua-match? @comment.inner "^/%+%+")
  (#offset! @comment.inner 0 3 0 -2))
