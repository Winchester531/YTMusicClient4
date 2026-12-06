#!/usr/bin/env python3
import inspect
import ytmusicapi.mixins.browsing as b
src = inspect.getsource(b)
i = src.find('def get_song')
print(src[i:i+4500])
