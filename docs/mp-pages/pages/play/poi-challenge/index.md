# pages/play/poi-challenge/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `exit`: opens navigateBack /subpackageRoam/nearby/index, navigateBack
- `onNavigate`

## State branches
- step === 'loading'
- step === 'photo'
- step === 'quiz'
- gap  and  (step === 'photo'  or  step === 'quiz')

## List fields
- (none)

## Visible copy
- 挑战暂时打不开
- 返回地图
- 导航

## Navigation
- redirectTo /subpackageRoam/citystamp/index
- redirectTo /subpackageRoam/nearby/index

## API
- /api/city/nodes/
- /api/city/nodes/{id}/complete
