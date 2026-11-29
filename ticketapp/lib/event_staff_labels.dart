import 'package:flutter/widgets.dart';

String staffLabel(
  BuildContext context,
  String source, [
  Map<String, Object?> values = const {},
]) {
  final language = Localizations.localeOf(context).languageCode;
  final entry = _labels[source];
  final text = entry == null
      ? source
      : language == 'kk'
      ? entry.$1
      : language == 'ru'
      ? entry.$2
      : source;
  return text.replaceAllMapped(
    RegExp(r'\{(\w+)\}'),
    (match) =>
        values.containsKey(match[1]) ? '${values[match[1]] ?? ''}' : match[0]!,
  );
}

const _labels = <String, (String, String)>{
  'Event team': ('Іс-шара командасы', 'Команда мероприятия'),
  'Refresh': ('Жаңарту', 'Обновить'),
  'Refresh team': ('Команданы жаңарту', 'Обновить команду'),
  'Try again': ('Қайталау', 'Повторить'),
  'Add team member': ('Команда мүшесін қосу', 'Добавить участника команды'),
  'Adding…': ('Қосылып жатыр…', 'Добавление…'),
  'Email address': ('Электрондық пошта', 'Электронная почта'),
  'Event role': ('Іс-шарадағы рөл', 'Роль на мероприятии'),
  'Owner': ('Иесі', 'Владелец'),
  'Manager': ('Менеджер', 'Менеджер'),
  'QR checker': ('QR тексеруші', 'Проверяющий QR-коды'),
  'Support staff': ('Қолдау қызметкері', 'Сотрудник поддержки'),
  'Your team': ('Сіздің командаңыз', 'Ваша команда'),
  'Team member added.': (
    'Команда мүшесі қосылды.',
    'Участник команды добавлен.',
  ),
  'Team member removed.': (
    'Команда мүшесі жойылды.',
    'Участник удалён из команды.',
  ),
  'No team members were returned.': (
    'Команда мүшелері табылмады.',
    'Сервер не вернул участников команды.',
  ),
  'Add an existing BiletFlow account by email.': (
    'BiletFlow-да тіркелген аккаунтты электрондық пошта арқылы қосыңыз.',
    'Добавьте существующий аккаунт BiletFlow по электронной почте.',
  ),
  'QR checkers scan and check in tickets for this event.': (
    'QR тексерушілер осы іс-шараның билеттерін сканерлеп, кіруді тіркейді.',
    'Проверяющие QR-коды сканируют билеты и отмечают вход на это мероприятие.',
  ),
  'Managers can manage QR checkers and support staff. Only owners or platform administrators can manage managers.':
      (
        'Менеджерлер QR тексерушілер мен қолдау қызметкерлерін басқара алады. Менеджерлерді тек иелері немесе платформа әкімшілері басқарады.',
        'Менеджеры управляют проверяющими QR-коды и поддержкой. Управлять менеджерами могут владельцы и администраторы платформы.',
      ),
  'Only event owners, managers, and platform administrators can view this team.':
      (
        'Бұл команданы тек іс-шара иелері, менеджерлер және платформа әкімшілері көре алады.',
        'Просматривать команду могут только владельцы мероприятия, менеджеры и администраторы платформы.',
      ),
  'Enter a valid email address.': (
    'Жарамды электрондық пошта мекенжайын енгізіңіз.',
    'Введите корректный адрес электронной почты.',
  ),
  'Remove team member': ('Команда мүшесін жою', 'Удалить участника команды'),
  'Remove': ('Жою', 'Удалить'),
  'Cancel': ('Бас тарту', 'Отмена'),
  'Remove {name} from this event?': (
    '{name} пайдаланушысын осы іс-шара командасынан жою керек пе?',
    'Удалить {name} из команды этого мероприятия?',
  ),
  'Their staff access to this event will be removed.': (
    'Олардың осы іс-шарадағы қызметкер ретіндегі рұқсаты жойылады.',
    'Доступ сотрудника к этому мероприятию будет удалён.',
  ),
  'The event owner cannot be removed.': (
    'Іс-шара иесін жою мүмкін емес.',
    'Владельца мероприятия нельзя удалить.',
  ),
  'Only the owner or an administrator can remove a manager.': (
    'Менеджерді тек иесі немесе әкімші жоя алады.',
    'Удалить менеджера может только владелец или администратор.',
  ),
  'The last change could not be confirmed. Refresh the team and review the saved entries before trying again.':
      (
        'Соңғы өзгеріс расталмады. Қайта әрекет етпес бұрын команданы жаңартып, сақталған жазбаларды тексеріңіз.',
        'Последнее изменение не удалось подтвердить. Обновите команду и проверьте сохранённые записи перед повторной попыткой.',
      ),
  'Showing previously loaded entries. Refresh the team before making changes.': (
    'Бұрын жүктелген жазбалар көрсетілген. Өзгеріс енгізбес бұрын команданы жаңартыңыз.',
    'Показаны ранее загруженные записи. Обновите команду перед изменениями.',
  ),
  'Could not load the event team.': (
    'Іс-шара командасын жүктеу мүмкін болмады.',
    'Не удалось загрузить команду мероприятия.',
  ),
  'Could not update the event team.': (
    'Іс-шара командасын өзгерту мүмкін болмады.',
    'Не удалось изменить команду мероприятия.',
  ),
  'No BiletFlow account uses this email. Ask them to register first.': (
    'Бұл поштаға тіркелген BiletFlow аккаунты жоқ. Алдымен тіркелуді сұраңыз.',
    'Аккаунт BiletFlow с такой почтой не найден. Попросите сначала зарегистрироваться.',
  ),
  'This person is already on the event team': (
    'Бұл адам іс-шара командасына қосылған',
    'Этот человек уже состоит в команде мероприятия',
  ),
  'This account is suspended': (
    'Бұл аккаунт бұғатталған',
    'Этот аккаунт заблокирован',
  ),
  'Managers can only manage check-in and support staff': (
    'Менеджерлер тек QR тексерушілер мен қолдау қызметкерлерін басқара алады',
    'Менеджеры могут управлять только проверяющими QR-коды и поддержкой',
  ),
  'The event owner cannot be changed here': (
    'Іс-шара иесін бұл жерде өзгерту мүмкін емес',
    'Владельца мероприятия нельзя изменить здесь',
  ),
  'Staff member not found': ('Қызметкер табылмады', 'Сотрудник не найден'),
  'You do not have permission for this event': (
    'Бұл іс-шараға рұқсатыңыз жоқ',
    'У вас нет доступа к этому мероприятию',
  ),
  'Event not found': ('Іс-шара табылмады', 'Мероприятие не найдено'),
};
