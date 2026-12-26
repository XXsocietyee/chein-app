"""allin3-03 (12-26, ui-1): taps wait for the account like links do, and every page gets the parameters it reads.
Readable without a compiler; the values themselves are tested in MPParityDeepLinkRouteTests.swift."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def block(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class PhoneLinkFormTests(unittest.TestCase):
    def test_a_code_without_an_answer_opens_the_code_step_of_the_link_form(self):
        form = block(read('App/AccountPhoneLinkView.swift'), 'L01PhoneLinkForm(', 'answer: {')
        self.assertIn('sent: model.state.codeSent,\n                unconfirmed: model.state.codeUnconfirmed,\n                locked:', form)
        self.assertIn('sent: Bool, unconfirmed: Bool = false, locked: Bool,', read('CheinUI/Sources/L01Frame/L01PhoneLink.swift'))


if __name__ == '__main__':
    unittest.main()
